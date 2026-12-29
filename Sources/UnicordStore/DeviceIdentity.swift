import Foundation
import UnicordEngine

/// This Mac's device identity, `device.json` in the local folder (`spec/store/local.md`, Device
/// identity; `device.schema.json`): the slug that names its logs and device file, and the
/// high-water mark that keeps entry ids from going backwards.
public struct DeviceIdentity: Sendable, Equatable, Codable {
  public var formatVersion = 1
  public var device: String
  public var created: String
  public var highWaterMs: Int

  enum CodingKeys: String, CodingKey {
    case formatVersion = "format_version"
    case device, created
    case highWaterMs = "high_water_ms"
  }

  public init(device: String, created: String, highWaterMs: Int) {
    self.device = device
    self.created = created
    self.highWaterMs = highWaterMs
  }

  static let path = "device.json"

  /// The identity this Mac writes the folder as, minted when it has none and the folder's
  /// `devices/` holds no device file; the device file is created when missing. Call inside
  /// `locked`. `now` is the clock in milliseconds since 1970; `random` draws the slug.
  public static func current(
    _ write: ManagedWrite, now: Int, random: inout some RandomNumberGenerator
  ) throws(StoreError) -> DeviceIdentity {
    let stored = try write.read(path, in: write.local)
    var identity: DeviceIdentity
    if let stored {
      guard let decoded = try? JSONDecoder().decode(Self.self, from: Data(stored)),
        decoded.formatVersion == 1
      else { throw .deviceUnknown }
      identity = decoded
    } else {
      guard try deviceFiles(write).isEmpty else { throw .deviceUnknown }
      var slug: String
      repeat {
        let hex = (0..<4).map { _ in String(random.next(upperBound: UInt8(16)), radix: 16) }
        slug = "mac-" + hex.joined()
      } while try write.read("devices/\(slug).md") != nil
      identity = DeviceIdentity(device: slug, created: instant(now), highWaterMs: 0)
      try identity.save(write, replacing: nil)
    }
    let file = "devices/\(identity.device).md"
    if let bytes = try write.read(file) {
      let text = String(decoding: bytes, as: UTF8.self)
      guard text.contains("\ncreated: \(identity.created)\n") else { throw .deviceUnknown }
    } else {
      try write.create(file, Array(identity.deviceFile(now: now).utf8))
    }
    return identity
  }

  /// Raises the mark to `milliseconds` and stores it, before the data file it guards is written.
  public mutating func raise(to milliseconds: Int, _ write: ManagedWrite) throws(StoreError) {
    guard milliseconds > highWaterMs else { return }
    let current = try write.read(Self.path, in: write.local)
    highWaterMs = milliseconds
    try save(write, replacing: current)
  }

  func save(_ write: ManagedWrite, replacing current: [UInt8]?) throws(StoreError) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
    guard let bytes = try? encoder.encode(self) else { throw .storage(Self.path) }
    // state: device identity
    try write.writeLocal(Self.path, Array(bytes) + [UInt8(ascii: "\n")], replacing: current)
  }

  static func deviceFiles(_ write: ManagedWrite) throws(StoreError) -> [String] {
    let folder = write.data.appending(path: "devices", directoryHint: .isDirectory)
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    return names.filter { $0.hasSuffix(".md") }
  }

  /// The device file the batch that first writes a folder creates (`spec/format/device.md`).
  func deviceFile(now: Int) -> String {
    """
    ---
    unicord: 1
    type: device
    device: \(device)
    title: \(device)
    platform: macos
    writes_format: 1
    created: \(created)
    last_seen: \(Self.instant(now))
    ---

    """
  }

  /// An instant as machine stamps are written: UTC with milliseconds.
  public static func instant(_ milliseconds: Int) -> String {
    let day = Day(number: Int((Double(milliseconds) / 86_400_000).rounded(.down)))
    let within = milliseconds - day.number * 86_400_000
    func pad(_ value: Int, _ width: Int) -> String {
      String(repeating: "0", count: max(0, width - String(value).count)) + String(value)
    }
    let clock = [within / 3_600_000, within / 60_000 % 60, within / 1000 % 60].map { pad($0, 2) }
    return "\(day)T\(clock.joined(separator: ":")).\(pad(within % 1000, 3))Z"
  }
}
