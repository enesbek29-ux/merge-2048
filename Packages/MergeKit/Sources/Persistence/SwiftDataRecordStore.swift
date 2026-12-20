#if canImport(SwiftData)
import Foundation
import MergeCore
import SwiftData

// MARK: - Şema (sürüm 1)

/// SwiftData şeması. Alan eklemek için yeni bir `VersionedSchema` + geçiş planı yazılır;
/// mevcut kayıtlar silinmez.
public enum RecordSchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    public static var models: [any PersistentModel.Type] { [GameRecord.self, ModeSummary.self] }

    /// Biten (veya yeniden başlatılan) her oyun için bir satır.
    @Model
    public final class GameRecord {
        public var id: UUID = UUID()
        public var gameIDRaw: String = GameID.classic.rawValue
        public var startedAt: Date = Date()
        public var endedAt: Date = Date()
        public var score: Int = 0
        public var highestTile: Int = 0
        public var mergeCount: Int = 0
        public var moveCount: Int = 0
        public var longestChain: Int = 0
        public var won: Bool = false

        public init(_ summary: GameSummary) {
            self.gameIDRaw = summary.gameID.rawValue
            self.startedAt = summary.startedAt
            self.endedAt = summary.endedAt
            self.score = summary.score
            self.highestTile = summary.highestTile
            self.mergeCount = summary.mergeCount
            self.moveCount = summary.moveCount
            self.longestChain = summary.longestChain
            self.won = summary.won
        }

        var value: GameSummary? {
            guard let gameID = GameID(rawValue: gameIDRaw) else { return nil }
            return GameSummary(
                gameID: gameID, startedAt: startedAt, endedAt: endedAt, score: score,
                highestTile: highestTile, mergeCount: mergeCount, moveCount: moveCount,
                longestChain: longestChain, won: won
            )
        }
    }

    /// Her mod için tek satır; ana ekran ve istatistikler binlerce kaydı taramadan açılır.
    @Model
    public final class ModeSummary {
        @Attribute(.unique) public var gameIDRaw: String = GameID.classic.rawValue
        public var bestScore: Int = 0
        public var highestTile: Int = 0
        public var gamesPlayed: Int = 0
        public var gamesWon: Int = 0
        public var totalMerges: Int = 0
        public var totalScore: Int = 0

        public init(gameID: GameID) {
            self.gameIDRaw = gameID.rawValue
        }

        var value: ModeSummaryValue? {
            guard let gameID = GameID(rawValue: gameIDRaw) else { return nil }
            return ModeSummaryValue(
                gameID: gameID, bestScore: bestScore, highestTile: highestTile,
                gamesPlayed: gamesPlayed, gamesWon: gamesWon,
                totalMerges: totalMerges, totalScore: totalScore
            )
        }

        func apply(_ value: ModeSummaryValue) {
            bestScore = value.bestScore
            highestTile = value.highestTile
            gamesPlayed = value.gamesPlayed
            gamesWon = value.gamesWon
            totalMerges = value.totalMerges
            totalScore = value.totalScore
        }
    }
}

public typealias GameRecord = RecordSchemaV1.GameRecord
public typealias ModeSummary = RecordSchemaV1.ModeSummary

public enum RecordMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [RecordSchemaV1.self] }
    public static var stages: [MigrationStage] { [] }
}

// MARK: - Depo

/// SwiftData tabanlı kayıt deposu (cihazda, çevrimdışı).
@MainActor
public final class SwiftDataRecordStore: RecordStoring {
    public let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    /// - Parameter inMemory: Testler ve önizlemeler için diske yazmaz.
    public init(inMemory: Bool = false) throws {
        let schema = Schema(versionedSchema: RecordSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        container = try ModelContainer(
            for: schema,
            migrationPlan: RecordMigrationPlan.self,
            configurations: [configuration]
        )
    }

    public func summary(for gameID: GameID) -> ModeSummaryValue {
        fetchSummary(gameID)?.value ?? ModeSummaryValue(gameID: gameID)
    }

    public func record(_ game: GameSummary) {
        context.insert(GameRecord(game))
        let model = fetchSummary(game.gameID) ?? {
            let created = ModeSummary(gameID: game.gameID)
            context.insert(created)
            return created
        }()
        var value = model.value ?? ModeSummaryValue(gameID: game.gameID)
        value.record(game)
        model.apply(value)
        save()
    }

    public func updateBestScoreIfHigher(_ score: Int, for gameID: GameID) {
        let model = fetchSummary(gameID) ?? {
            let created = ModeSummary(gameID: gameID)
            context.insert(created)
            return created
        }()
        guard score > model.bestScore else { return }
        model.bestScore = score
        save()
    }

    public func recentGames(limit: Int, gameID: GameID?) -> [GameSummary] {
        var descriptor = FetchDescriptor<GameRecord>(sortBy: [SortDescriptor(\.endedAt, order: .reverse)])
        if let raw = gameID?.rawValue {
            descriptor.predicate = #Predicate<GameRecord> { $0.gameIDRaw == raw }
        }
        descriptor.fetchLimit = limit
        let records = (try? context.fetch(descriptor)) ?? []
        return records.compactMap(\.value)
    }

    public func removeAll() {
        do {
            try context.delete(model: GameRecord.self)
            try context.delete(model: ModeSummary.self)
        } catch {
            assertionFailure("Kayıtlar silinemedi: \(error)")
        }
        save()
    }

    private func fetchSummary(_ gameID: GameID) -> ModeSummary? {
        let raw = gameID.rawValue
        var descriptor = FetchDescriptor<ModeSummary>(predicate: #Predicate<ModeSummary> { $0.gameIDRaw == raw })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func save() {
        do {
            try context.save()
        } catch {
            // Kayıt hatası oyunu durdurmamalı; bir sonraki kayıtta yeniden denenir.
            assertionFailure("SwiftData kaydı başarısız: \(error)")
        }
    }
}
#endif
