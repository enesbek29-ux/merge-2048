import Foundation

/// Küçük bir Codable değeri tek bir JSON dosyasında saklar (atomik yazma).
///
/// Okunamayan veya bozuk dosya sessizce yok sayılır ve varsayılan değerle devam edilir:
/// başarım ya da günlük hedef verisi bozulsa bile oyun açılmalıdır.
struct JSONFile<Value: Codable>: Sendable {
    let url: URL

    func load() -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder.progression.decode(Value.self, from: data)
    }

    func save(_ value: Value) {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            let data = try JSONEncoder.progression.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            assertionFailure("İlerleme dosyası yazılamadı: \(error)")
        }
    }

    func delete() {
        try? FileManager.default.removeItem(at: url)
    }
}

extension JSONEncoder {
    static var progression: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}

extension JSONDecoder {
    static var progression: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

/// İlerleme dosyalarının varsayılan klasörü: Application Support/MERGE2048/Progress.
public enum ProgressionStorage {
    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("MERGE2048", isDirectory: true)
            .appendingPathComponent("Progress", isDirectory: true)
    }
}
