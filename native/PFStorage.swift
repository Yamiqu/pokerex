import Foundation
import UIKit

/// JS submits small per-key changes. Disk encoding and replacement run on this queue in issue order.
final class PFStorage {
  let queue = DispatchQueue(label: "app.paneferry.rn.storage", qos: .userInitiated)
  private var pending: [String: String?] = [:]
  private var timer: DispatchWorkItem?
  private let directory = URL.applicationSupportDirectory.appendingPathComponent(
    "PaneFerryRN", isDirectory: true)

  private var unlockObserver: NSObjectProtocol?
  init() {
    unlockObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil, queue: nil
    ) { [weak self] _ in
      guard let self else { return }
      self.queue.async { try? self.flush() }
    }
  }
  deinit { if let unlockObserver { NotificationCenter.default.removeObserver(unlockObserver) } }

  private func excludeFromBackup(_ url: URL) throws {
    var writable = url
    var settings = URLResourceValues()
    settings.isExcludedFromBackup = true
    try writable.setResourceValues(settings)
  }
  func read() throws -> String {
    try flush()
    let files = try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: nil)
    var records: [String: String] = [:]
    for f in files where f.pathExtension == "record" {
      let entry = try JSONDecoder().decode([String].self, from: Data(contentsOf: f))
      if entry.count == 2 { records[entry[0]] = entry[1] }
    }
    return String(decoding: try JSONEncoder().encode(records), as: UTF8.self)
  }
  func put(_ key: String, _ value: String?, _ durable: Bool) throws {
    pending.updateValue(value, forKey: key)
    if durable {
      try flush()
      return
    }
    guard timer == nil else { return }
    let work = DispatchWorkItem { [weak self] in try? self?.flush() }
    timer = work
    queue.asyncAfter(deadline: .now() + 0.22, execute: work)
  }
  func flush() throws {
    timer?.cancel()
    timer = nil
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.protectionKey: FileProtectionType.complete])
    try excludeFromBackup(directory)
    for (key, value) in pending {
      let f = directory.appendingPathComponent(digest(key) + ".record")
      if let value {
        try JSONEncoder().encode([key, value]).write(
          to: f, options: [.atomic, .completeFileProtection])
        try excludeFromBackup(f)
      } else if FileManager.default.fileExists(atPath: f.path) {
        try FileManager.default.removeItem(at: f)
      }
      pending.removeValue(forKey: key)
    }
  }
}
