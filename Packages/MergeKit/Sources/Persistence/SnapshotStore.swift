import Foundation
import MergeCore

/// Devam eden oyunların anlık görüntülerini saklar.
///
/// • Her mod kendi dosyasına yazar: `<kök>/Saves/<gameID>.json`.
/// • Yazma atomiktir (önce geçici dosya, sonra yer değiştirme); yarım dosya oluşmaz.
/// • Okunamayan dosya `Saves/corrupt/` altına taşınır ve yalnızca o mod yeni oyunla açılır.
public struct SnapshotStore: Sendable {
    /// Dosya biçiminin sürümü. Biçim değişirse artırılır ve `load` eski sürümü dönüştürür.
    public static let currentSchemaVersion = 1

    public enum LoadResult<Payload> {
        /// Bu mod için kayıt yok.
        case empty
        case loaded(Payload)
        /// Dosya vardı ama okunamadı; karantinaya alındı.
        case corrupted(quarantinedTo: URL?)
    }

    /// Diskteki zarf. `payload`, motorun kendi `Codable` durumudur.
    struct Envelope<Payload: Codable>: Codable {
        var schemaVersion: Int
        var gameID: GameID
        var savedAt: Date
        var payload: Payload
    }

    public let directory: URL

    /// - Parameter rootDirectory: Varsayılan, uygulamanın Application Support klasörüdür.
    public init(rootDirectory: URL? = nil) {
        let root = rootDirectory ?? Self.defaultRoot()
        self.directory = root.appendingPathComponent("Saves", isDirectory: true)
    }

    public func fileURL(for gameID: GameID) -> URL {
        directory.appendingPathComponent("\(gameID.rawValue).json", isDirectory: false)
    }

    public func hasSnapshot(for gameID: GameID) -> Bool {
        FileManager.default.fileExists(atPath: fileURL(for: gameID).path)
    }

    public func save<Payload: Codable>(_ payload: Payload, for gameID: GameID, now: Date = Date()) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let envelope = Envelope(
            schemaVersion: Self.currentSchemaVersion,
            gameID: gameID,
            savedAt: now,
            payload: payload
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(envelope)
        try data.write(to: fileURL(for: gameID), options: .atomic)
    }

    public func load<Payload: Codable>(_ type: Payload.Type, for gameID: GameID) -> LoadResult<Payload> {
        let url = fileURL(for: gameID)
        guard FileManager.default.fileExists(atPath: url.path) else { return .empty }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let envelope = try decoder.decode(Envelope<Payload>.self, from: data)
            guard envelope.gameID == gameID,
                  envelope.schemaVersion <= Self.currentSchemaVersion else {
                return .corrupted(quarantinedTo: quarantine(url))
            }
            return .loaded(envelope.payload)
        } catch {
            return .corrupted(quarantinedTo: quarantine(url))
        }
    }

    /// Oyun bittiğinde veya yeniden başlatıldığında kaydı siler.
    public func delete(for gameID: GameID) {
        try? FileManager.default.removeItem(at: fileURL(for: gameID))
    }

    private func quarantine(_ url: URL) -> URL? {
        let folder = directory.appendingPathComponent("corrupt", isDirectory: true)
        let stamp = Int(Date().timeIntervalSince1970)
        let destination = folder.appendingPathComponent("\(stamp)-\(url.lastPathComponent)")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: url, to: destination)
            return destination
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    private static func defaultRoot() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("MERGE2048", isDirectory: true)
    }
}
