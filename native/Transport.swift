import Combine
import Darwin
import Foundation
import Network
import Security

private func isLocalHost(_ host: String) -> Bool {
  let h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
  if h == "localhost" || h.hasSuffix(".local") || h == "::1" || h.hasPrefix("fe80:") {
    return true
  }
  let parts = h.split(separator: ".").compactMap { Int($0) }
  guard parts.count == 4, parts.allSatisfy({ (0...255).contains($0) }) else { return false }
  if parts[0] == 10 || parts[0] == 127 { return true }
  if parts[0] == 192 && parts[1] == 168 { return true }
  if parts[0] == 169 && parts[1] == 254 { return true }
  if parts[0] == 172 && (16...31).contains(parts[1]) { return true }
  return false
}
private func resolvedIPv4(_ addresses: [Data]?) -> String? {
  guard let addresses else { return nil }
  for data in addresses {
    let ip: String? = data.withUnsafeBytes { raw in
      guard raw.count >= MemoryLayout<sockaddr_in>.size,
        let sa = raw.bindMemory(to: sockaddr.self).baseAddress,
        sa.pointee.sa_family == sa_family_t(AF_INET)
      else { return nil }
      var addr = raw.bindMemory(to: sockaddr_in.self).baseAddress!.pointee.sin_addr
      var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
      guard inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil else { return nil }
      let s = String(cString: buf)
      return s.hasPrefix("169.254.") || s == "127.0.0.1" ? nil : s
    }
    if let ip { return ip }
  }
  return nil
}

typealias Object = [String: Any]
extension Dictionary where Key == String, Value == Any {
  func str(_ key: String) -> String { self[key] as? String ?? "" }
  func rows(_ key: String) -> [Object] { self[key] as? [Object] ?? [] }
}
private final class Pins: NSObject, URLSessionDelegate, @unchecked Sendable {
  let pin: String?
  let identity: PhoneIdentity
  private let lock = NSLock()
  private var observed: String?
  init(pin: String?, identity: PhoneIdentity) {
    self.pin = pin
    self.identity = identity
  }
  var fingerprint: String? { lock.withLock { observed } }
  func urlSession(
    _ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    switch challenge.protectionSpace.authenticationMethod {
    case NSURLAuthenticationMethodClientCertificate:
      completionHandler(
        .useCredential,
        URLCredential(identity: identity.identity, certificates: nil, persistence: .forSession))
    case NSURLAuthenticationMethodServerTrust:
      guard let trust = challenge.protectionSpace.serverTrust,
        let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first
      else {
        completionHandler(.cancelAuthenticationChallenge, nil)
        return
      }
      guard SecTrustSetPolicies(trust, SecPolicyCreateBasicX509()) == errSecSuccess,
        SecTrustSetAnchorCertificates(trust, [leaf] as CFArray) == errSecSuccess,
        SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess,
        SecTrustEvaluateWithError(trust, nil)
      else {
        completionHandler(.cancelAuthenticationChallenge, nil)
        return
      }
      let actual = sha(SecCertificateCopyData(leaf) as Data)
      let accepted = lock.withLock { () -> Bool in
        guard (pin == nil || pin == actual) && (observed == nil || observed == actual) else {
          return false
        }
        observed = actual
        return true
      }
      completionHandler(
        accepted ? .useCredential : .cancelAuthenticationChallenge,
        accepted ? URLCredential(trust: trust) : nil)
    default: completionHandler(.performDefaultHandling, nil)
    }
  }
}
final class Link: @unchecked Sendable {
  let url: URL
  let identity: PhoneIdentity
  private let delegate: Pins
  private let session: URLSession
  var peerPin: String? { delegate.fingerprint }
  convenience init(_ address: String, pin: String?, slot: String) throws {
    try self.init(address, pin: pin, identity: PhoneIdentity.open(slot))
  }
  init(_ address: String, pin: String?, identity: PhoneIdentity) throws {
    guard let u = URL(string: address), u.scheme == "https", u.host != nil, u.user == nil,
      u.password == nil
    else { throw FerryError("Mac 地址无效") }
    url = u
    self.identity = identity
    delegate = Pins(pin: pin, identity: identity)
    let cfg = URLSessionConfiguration.ephemeral
    cfg.tlsMinimumSupportedProtocolVersion = .TLSv13
    cfg.timeoutIntervalForRequest = 12
    cfg.waitsForConnectivity = false
    cfg.httpMaximumConnectionsPerHost = 4
    // Bypass system HTTP/SOCKS proxies for direct LAN/Bonjour peers so local mTLS is never hijacked.
    if let host = u.host, isLocalHost(host) {
      cfg.connectionProxyDictionary = [:]
    }
    session = URLSession(configuration: cfg, delegate: delegate, delegateQueue: nil)
  }
  deinit { session.invalidateAndCancel() }
  func post(_ path: String, _ data: Object) async throws -> Object {
    var req = URLRequest(url: url.appendingPathComponent(path))
    req.httpMethod = "POST"
    let body = try JSONSerialization.data(withJSONObject: data)
    req.httpBody = body
    if body.count > 100_000 { req.timeoutInterval = 30 }
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    let (bytes, response) = try await session.data(for: req)
    guard let res = response as? HTTPURLResponse,
      let object = try JSONSerialization.jsonObject(with: bytes) as? Object
    else { throw FerryError("Mac 返回了无效回执") }
    guard res.statusCode == 200 else { throw FerryError(object.str("error")) }
    return object
  }
  func pairing(name: String, token: String) async throws -> (
    handle: String, code: String, mac: String, pin: String
  ) {
    let secret = try randomSecret()
    let a = try await post("pair/start", ["name": name, "token": token, "commit": digest(secret)])
    guard let pin = peerPin, pin == a.str("pin"), !a.str("handle").isEmpty else {
      throw FerryError("Mac 证书不匹配")
    }
    let code = PairProof.code(
      handle: a.str("handle"), challenge: a.str("nonce"), secret: secret, serverPin: pin,
      phonePin: identity.fingerprint)
    let result = try await post("pair/reveal", ["handle": a.str("handle"), "secret": secret])
    guard result.str("code") == code else { throw FerryError("两端校验码不一致") }
    return (a.str("handle"), code, a.str("mac"), pin)
  }
}
final class Nearby: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
  @Published var hosts: [String: String] = [:]
  @Published var error = ""
  private var searching = false
  private(set) var routes: [String: String] = [:]
  private let browser = NetServiceBrowser()
  private var services: [NetService] = []
  func start() {
    guard !searching else { return }
    searching = true
    browser.delegate = self
    browser.searchForServices(ofType: "_paneferry._tcp.", inDomain: "local.")
  }
  func stop() {
    searching = false
    routes = [:]
    hosts = [:]
    browser.stop()
    for service in services { service.stop() }
    services = []
  }
  func netServiceBrowser(
    _ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool
  ) {
    services.append(service)
    service.delegate = self
    service.resolve(withTimeout: 4)
  }
  func netServiceDidResolveAddress(_ sender: NetService) {
    let rawHost = sender.hostName?.trimmingCharacters(in: CharacterSet(charactersIn: "."))
    guard let host = resolvedIPv4(sender.addresses) ?? rawHost, !host.isEmpty else { return }
    let url = "https://" + host + ":" + String(sender.port)
    hosts[sender.name] = url
    if let data = sender.txtRecordData(),
      let id = NetService.dictionary(fromTXTRecord: data)["id"].flatMap({
        String(data: $0, encoding: .utf8)
      })
    {
      routes[id] = url
    }
  }
  func netServiceBrowser(
    _ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool
  ) { hosts.removeValue(forKey: service.name) }
  func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
    error = "无法发现附近设备，请在系统设置中允许本地网络。"
  }
}
