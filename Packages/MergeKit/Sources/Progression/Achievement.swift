import MergeCore

/// Uygulamadaki başarımlar.
///
/// Başlık ve açıklama İngilizce kaynak metinlerdir; arayüz bunları yerelleştirme
/// anahtarı olarak kullanır (Türkçe çeviriler String Catalog'da).
public enum AchievementID: String, CaseIterable, Codable, Sendable, Identifiable {
    case firstMerge
    case club512
    case master1024
    case master2048
    case chainMaster
    case dropLegend

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .firstMerge: "First Merge"
        case .club512: "512 Club"
        case .master1024: "1024 Master"
        case .master2048: "2048 Master"
        case .chainMaster: "Chain Master"
        case .dropLegend: "Drop Legend"
        }
    }

    public var detail: String {
        switch self {
        case .firstMerge: "Merge two numbers in any mode."
        case .club512: "Reach a 512 tile in any mode."
        case .master1024: "Reach a 1024 tile in any mode."
        case .master2048: "Reach 2048 in any mode."
        case .chainMaster: "Connect 6 tiles in Connect 2248 or chain 4 merges in Drop Mode."
        case .dropLegend: "Reach a 1024 block in Drop Mode."
        }
    }

    /// SF Symbol adı.
    public var symbol: String {
        switch self {
        case .firstMerge: "sparkles"
        case .club512: "seal.fill"
        case .master1024: "star.fill"
        case .master2048: "crown.fill"
        case .chainMaster: "link"
        case .dropLegend: "drop.fill"
        }
    }
}

/// Başarım kuralları: saf fonksiyonlar, kolayca test edilir.
public enum AchievementRules {
    /// Connect'te bu uzunlukta (veya daha uzun) bir bağlantı "Chain Master" açar.
    public static let connectChainTarget = 6
    /// Drop Mode'da tek bırakmada bu kadar art arda birleşme "Chain Master" açar.
    public static let dropChainTarget = 4

    /// Olayların açtığı başarımlar (zaten açık olanlar dahil edilmez), tanım sırasıyla.
    public static func unlocked(
        by events: [GameEvent],
        in game: GameID,
        excluding already: Set<AchievementID> = []
    ) -> [AchievementID] {
        var found = Set<AchievementID>()
        for event in events {
            switch event {
            case .merged(let value, _):
                found.insert(.firstMerge)
                found.formUnion(tileAchievements(value, in: game))
            case .reachedTile(let value):
                found.formUnion(tileAchievements(value, in: game))
            case .won:
                found.insert(.master2048)
            case .chain(let length):
                let target = game == .drop ? dropChainTarget : connectChainTarget
                if game != .classic && length >= target { found.insert(.chainMaster) }
            default:
                break
            }
        }
        return AchievementID.allCases.filter { found.contains($0) && !already.contains($0) }
    }

    /// Kayda geçen oyun özetinden açılanlar (olaylar kaçırıldıysa telafi eder).
    public static func unlocked(
        by summary: GameSummary,
        excluding already: Set<AchievementID> = []
    ) -> [AchievementID] {
        var found = tileAchievements(summary.highestTile, in: summary.gameID)
        if summary.mergeCount > 0 { found.insert(.firstMerge) }
        if summary.won { found.insert(.master2048) }
        let target = summary.gameID == .drop ? dropChainTarget : connectChainTarget
        if summary.gameID != .classic && summary.longestChain >= target { found.insert(.chainMaster) }
        return AchievementID.allCases.filter { found.contains($0) && !already.contains($0) }
    }

    private static func tileAchievements(_ value: Int, in game: GameID) -> Set<AchievementID> {
        var result = Set<AchievementID>()
        if value >= 512 { result.insert(.club512) }
        if value >= 1024 { result.insert(.master1024) }
        if value >= 2048 { result.insert(.master2048) }
        if game == .drop && value >= 1024 { result.insert(.dropLegend) }
        return result
    }
}
