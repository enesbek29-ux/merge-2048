import Charts
import DesignSystem
import MergeCore
import Persistence
import Progression
import SwiftUI

/// İstatistikler sekmesi: başarımlar, mod filtresi, özet kartları ve son oyunlar grafiği.
public struct StatisticsView: View {
    private let records: any RecordStoring
    private let achievements: AchievementCenter

    @State private var filter: StatsFilter = .all
    @State private var snapshot = StatsSnapshot()

    public init(records: any RecordStoring, achievements: AchievementCenter) {
        self.records = records
        self.achievements = achievements
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.m) {
                    NavigationLink {
                        AchievementsView(center: achievements)
                    } label: {
                        AchievementsSummaryCard(center: achievements)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("stats.achievements")

                    Picker("Mode", selection: $filter) {
                        ForEach(StatsFilter.allCases) { item in
                            Text(LocalizedStringKey(item.title)).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("stats.filter")

                    if snapshot.isEmpty {
                        EmptyStatsCard()
                    } else {
                        MetricsGrid(snapshot: snapshot)
                        RecentGamesChart(points: snapshot.recent, colorByMode: filter == .all)
                    }
                }
                .frame(maxWidth: 640)
                .padding(.horizontal, Spacing.m)
                .padding(.bottom, Spacing.xl)
                .frame(maxWidth: .infinity)
            }
            .background(MergeBackground())
            .navigationTitle(Text("Statistics"))
            .mergeNavigationChrome()
        }
        .onAppear(perform: refresh)
        .onChange(of: filter) { _, _ in refresh() }
    }

    private func refresh() {
        snapshot = StatsSnapshot.make(records: records, filter: filter)
    }
}

// MARK: - Parçalar

private struct AchievementsSummaryCard: View {
    let center: AchievementCenter

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Text("Achievements")
                    .font(MergeFont.headline)
                    .foregroundStyle(MergeColor.textPrimary)
                Spacer()
                Text(verbatim: "\(center.unlockedCount)/\(center.totalCount)")
                    .font(MergeFont.headline.monospacedDigit())
                    .foregroundStyle(MergeColor.accentSecondary)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(MergeColor.textSecondary)
            }
            HStack(spacing: Spacing.xs) {
                ForEach(AchievementID.allCases) { id in
                    AchievementBadge(id: id, unlocked: center.isUnlocked(id), size: 40)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(Spacing.m)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Achievements"))
        .accessibilityValue(Text(verbatim: "\(center.unlockedCount)/\(center.totalCount)"))
    }
}

/// Yuvarlak başarım rozeti.
struct AchievementBadge: View {
    let id: AchievementID
    let unlocked: Bool
    let size: CGFloat

    var body: some View {
        Image(systemName: unlocked ? id.symbol : "lock.fill")
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(unlocked ? Color(hex: 0x1F1300) : MergeColor.textSecondary.opacity(0.6))
            .frame(width: size, height: size)
            .background {
                if unlocked {
                    Circle().fill(LinearGradient(
                        colors: [Color(hex: 0xFBBF24), MergeColor.accentSecondary],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .shadow(color: MergeColor.accentSecondary.opacity(0.4), radius: 6)
                } else {
                    Circle().fill(MergeColor.board)
                }
            }
            .accessibilityHidden(true)
    }
}

private struct MetricsGrid: View {
    let snapshot: StatsSnapshot

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
            MetricCard(title: "Games Played", value: Text(snapshot.gamesPlayed, format: .number), symbol: "gamecontroller.fill")
            MetricCard(title: "Wins", value: Text(verbatim: "\(snapshot.gamesWon) · \(snapshot.winRate.formatted(.percent.precision(.fractionLength(0))))"), symbol: "trophy.fill")
            MetricCard(title: "Best Score", value: Text(snapshot.bestScore, format: .number), symbol: "star.fill", highlighted: true)
            MetricCard(title: "Highest Tile", value: Text(snapshot.highestTile, format: .number), symbol: "square.fill")
            MetricCard(title: "Average Score", value: Text(snapshot.averageScore, format: .number), symbol: "chart.line.uptrend.xyaxis")
            MetricCard(title: "Total Merges", value: Text(snapshot.totalMerges, format: .number), symbol: "arrow.triangle.merge")
            MetricCard(title: "Play Time", value: Text(Duration.seconds(snapshot.totalPlayTime).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))), symbol: "clock.fill")
            MetricCard(title: "Longest Chain", value: Text(snapshot.longestChain, format: .number), symbol: "link")
        }
    }
}

private struct MetricCard: View {
    let title: LocalizedStringKey
    let value: Text
    let symbol: String
    var highlighted = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
            }
            .font(MergeFont.caption)
            .foregroundStyle(MergeColor.textSecondary)
            value
                .font(MergeFont.scoreValue)
                .foregroundStyle(highlighted ? MergeColor.accentSecondary : MergeColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.s)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct RecentGamesChart: View {
    let points: [StatsPoint]
    let colorByMode: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Recent Games")
                .font(MergeFont.headline)
                .foregroundStyle(MergeColor.textPrimary)
            if points.count < 2 {
                Text("Play a few more games to see your trend.")
                    .font(MergeFont.caption)
                    .foregroundStyle(MergeColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart(points) { point in
                    LineMark(x: .value("Game", point.index), y: .value("Score", point.score))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(MergeColor.accent.opacity(0.6))
                    PointMark(x: .value("Game", point.index), y: .value("Score", point.score))
                        .foregroundStyle(by: .value("Mode", colorByMode ? modeName(point.gameID) : "—"))
                        .symbolSize(36)
                }
                .chartForegroundStyleScale(scale)
                .chartLegend(colorByMode ? .visible : .hidden)
                .chartXAxis(.hidden)
                .frame(height: 180)
                .accessibilityLabel(Text("Recent Games"))
            }
        }
        .padding(Spacing.m)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    private var scale: KeyValuePairs<String, Color> {
        colorByMode
            ? ["Classic": MergeColor.accent, "Connect": Color(hex: 0x38BDF8), "Drop": MergeColor.accentSecondary]
            : ["—": MergeColor.accent]
    }

    private func modeName(_ id: GameID) -> String {
        switch id {
        case .classic: "Classic"
        case .connect: "Connect"
        case .drop: "Drop"
        }
    }
}

private struct EmptyStatsCard: View {
    var body: some View {
        VStack(spacing: Spacing.s) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 36, weight: .semibold))
                .foregroundStyle(MergeColor.accent)
            Text("No games yet")
                .font(MergeFont.headline)
                .foregroundStyle(MergeColor.textPrimary)
            Text("Finish or restart a game and your statistics will appear here.")
                .font(MergeFont.caption)
                .foregroundStyle(MergeColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(Spacing.l)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

/// Tüm başarımların listesi.
struct AchievementsView: View {
    let center: AchievementCenter

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.s) {
                ForEach(AchievementID.allCases) { id in
                    let date = center.unlocked[id]
                    HStack(spacing: Spacing.m) {
                        AchievementBadge(id: id, unlocked: date != nil, size: 52)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(LocalizedStringKey(id.title))
                                .font(MergeFont.headline)
                                .foregroundStyle(date != nil ? MergeColor.textPrimary : MergeColor.textSecondary)
                            Text(LocalizedStringKey(id.detail))
                                .font(MergeFont.caption)
                                .foregroundStyle(MergeColor.textSecondary)
                            if let date {
                                Text(date, format: .dateTime.day().month().year())
                                    .font(MergeFont.caption)
                                    .foregroundStyle(MergeColor.accentSecondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(Spacing.m)
                    .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(Text(date != nil ? "Unlocked" : "Locked"))
                }
            }
            .frame(maxWidth: 640)
            .padding(Spacing.m)
            .frame(maxWidth: .infinity)
        }
        .background(MergeBackground())
        .navigationTitle(Text("Achievements"))
        .mergeNavigationChrome()
    }
}
