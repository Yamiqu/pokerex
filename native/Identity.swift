import CryptoKit
import Foundation
import Security

struct FerryError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}
func sha(_ data: Data) -> String {
  SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}
func digest(_ text: String) -> String { sha(Data(text.utf8)) }
func randomSecret() throws -> String {
  var bytes = [UInt8](repeating: 0, count: 32)
  guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
    throw FerryError("无法生成随机数")
  }
  return Data(bytes).map { String(format: "%02x", $0) }.joined()
}
// X.509 uses DER. Sign the certificate with the non-exported Keychain SecKey.
enum DER {
  static func tlv(_ tag: UInt8, _ value: Data) -> Data {
    var count = value.count
    var bytes: [UInt8] = []
    if count < 128 {
      bytes = [UInt8(count)]
    } else {
      while count > 0 {
        bytes.insert(UInt8(count & 255), at: 0)
        count >>= 8
      }
      bytes.insert(0x80 | UInt8(bytes.count), at: 0)
    }
    return Data([tag] + bytes) + value
  }
  static func seq(_ parts: Data...) -> Data { tlv(0x30, parts.reduce(Data(), +)) }
  static func oid(_ bytes: [UInt8]) -> Data { tlv(6, Data(bytes)) }
  static func certificate(_ key: SecKey) throws -> Data {
    guard let pub = SecKeyCopyPublicKey(key),
      let bits = SecKeyCopyExternalRepresentation(pub, nil) as Data?
    else { throw FerryError("设备公钥不可用") }
    let sigAlg = seq(oid([0x2a, 0x86, 0x48, 0xce, 0x3d, 4, 3, 2]))
    let pubAlg = seq(
      oid([0x2a, 0x86, 0x48, 0xce, 0x3d, 2, 1]), oid([0x2a, 0x86, 0x48, 0xce, 0x3d, 3, 1, 7]))
    let name = seq(tlv(0x31, seq(oid([0x55, 4, 3]), tlv(0x0c, Data("PaneFerry iPhone".utf8)))))
    let fmt = DateFormatter()
    fmt.locale = Locale(identifier: "en_US_POSIX")
    fmt.timeZone = TimeZone(secondsFromGMT: 0)
    fmt.dateFormat = "yyyyMMddHHmmss'Z'"
    let dates = seq(
      tlv(0x18, Data(fmt.string(from: Date().addingTimeInterval(-86400)).utf8)),
      tlv(0x18, Data(fmt.string(from: Date().addingTimeInterval(86400 * 365 * 5)).utf8)))
    let serial = Data([1]) + Data(SHA256.hash(data: bits).prefix(15))
    let body = seq(
      tlv(0xa0, tlv(2, Data([2]))), tlv(2, serial), sigAlg, name, dates, name,
      seq(pubAlg, tlv(3, Data([0]) + bits)))
    guard
      let sig = SecKeyCreateSignature(key, .ecdsaSignatureMessageX962SHA256, body as CFData, nil)
        as Data?
    else { throw FerryError("设备证书签名失败") }
    return seq(body, sigAlg, tlv(3, Data([0]) + sig))
  }
}
struct PhoneIdentity {
  let identity: SecIdentity
  let fingerprint: String
  static func open(_ slot: String) throws -> Self {
    let label = "PaneFerryRN." + slot
    let keyQuery: [CFString: Any] = [
      kSecClass: kSecClassKey, kSecAttrApplicationTag: Data(label.utf8),
      kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom,
    ]
    let certQuery: [CFString: Any] = [kSecClass: kSecClassCertificate, kSecAttrLabel: label]
    var ref: CFTypeRef?
    if SecItemCopyMatching(certQuery.merging([kSecReturnRef: true]) { $1 } as CFDictionary, &ref)
      != errSecSuccess
    {
      var keyRef: CFTypeRef?
      let key: SecKey
      if SecItemCopyMatching(
        keyQuery.merging([kSecReturnRef: true]) { $1 } as CFDictionary, &keyRef) == errSecSuccess
      {
        key = keyRef as! SecKey
      } else {
        let privateAttrs: [CFString: Any] = [
          kSecAttrIsPermanent: true, kSecAttrApplicationTag: Data(label.utf8),
          kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        let attrs: [CFString: Any] = [
          kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeySizeInBits: 256,
          kSecPrivateKeyAttrs: privateAttrs,
        ]
        guard let generated = SecKeyCreateRandomKey(attrs as CFDictionary, nil) else {
          throw FerryError("无法创建钥匙串身份")
        }
        key = generated
      }
      let data = try DER.certificate(key)
      guard let cert = SecCertificateCreateWithData(nil, data as CFData) else {
        throw FerryError("无法读取设备证书")
      }
      let result = SecItemAdd(
        [kSecClass: kSecClassCertificate, kSecAttrLabel: label, kSecValueRef: cert] as CFDictionary,
        nil)
      guard result == errSecSuccess || result == errSecDuplicateItem else {
        throw FerryError("无法保存设备证书")
      }
      ref = cert
    }
    let cert = ref as! SecCertificate
    var keyRef: CFTypeRef?
    guard
      SecItemCopyMatching(keyQuery.merging([kSecReturnRef: true]) { $1 } as CFDictionary, &keyRef)
        == errSecSuccess,
      let keyRef
    else { throw FerryError("找不到设备私钥") }
    return try make(key: keyRef as! SecKey, cert: cert)
  }
  static func make(key: SecKey, cert: SecCertificate) throws -> Self {
    guard let identity = SecIdentityCreate(nil, cert, key) else { throw FerryError("证书与私钥不匹配") }
    return Self(identity: identity, fingerprint: sha(SecCertificateCopyData(cert) as Data))
  }
  static func remove(_ slot: String) {
    let label = "PaneFerryRN." + slot
    SecItemDelete([kSecClass: kSecClassCertificate, kSecAttrLabel: label] as CFDictionary)
    SecItemDelete(
      [kSecClass: kSecClassKey, kSecAttrApplicationTag: Data(label.utf8)] as CFDictionary)
  }
}

enum PairProof {
  static func code(
    handle: String, challenge: String, secret: String, serverPin: String, phonePin: String
  ) -> String {
    let hash = digest([handle, challenge, secret, serverPin, phonePin].joined(separator: "|"))
    let digits = Array(hash.prefix(9).uppercased())
    return stride(from: 0, to: 9, by: 3).map { String(digits[$0..<$0 + 3]) }.joined(separator: " ")
  }
}
