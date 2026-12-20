import ClassicFeature
import ConnectFeature
import DropFeature
import DesignSystem
import Preferences
import SettingsFeature
import StatsFeature
import SwiftUI

/// Ana gezinme: Ana Sayfa · Oyunlar · İstatistikler · Ayarlar.
struct RootView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var launcher: GameLauncher?
    @State private var tab: Tab = .home

    enum Tab: Hashable {
        case home, games, statistics, settings
    }

    var body: some View {
        Group {
            if let launcher {
                tabs(launcher)
            } else {
                MergeBackground()
            }
        }
        .onAppear {
            if launcher == nil { launcher = GameLauncher(environment: environment) }
        }
    }

    @ViewBuilder
    private func tabs(_ launcher: GameLauncher) -> some View {
        @Bindable var launcher = launcher
        TabView(selection: $tab) {
            HomeView(launcher: launcher, showStatistics: { tab = .statistics })
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(Tab.home)
            GamesView(launcher: launcher)
                .tabItem { Label("Games", systemImage: "gamecontroller.fill") }
                .tag(Tab.games)
            StatisticsView(records: environment.records, achievements: environment.achievements)
                .tabItem { Label("Statistics", systemImage: "chart.bar.fill") }
                .tag(Tab.statistics)
            SettingsView(
                settings: environment.settings,
                records: environment.records,
                achievements: environment.achievements,
                dailyGoal: environment.dailyGoal,
                feedbackEmail: AppInfo.feedbackEmail
            )
            .tabItem { Label("Settings", systemImage: "gearshape.fill") }
            .tag(Tab.settings)
        }
        .tint(MergeColor.accent)
        .achievementBanner(environment.achievements)
        .fullScreenCover(item: $launcher.activeGame, onDismiss: launcher.refresh) { game in
            GameScreen(game: game, onExit: launcher.close)
                .environment(environment)
                .themed(by: environment.settings)
                .achievementBanner(environment.achievements)
        }
        .onChange(of: tab) { _, _ in launcher.refresh() }
    }
}

/// Tam ekran oyun.
private struct GameScreen: View {
    let game: GameLauncher.ActiveGame
    let onExit: () -> Void

    var body: some View {
        switch game {
        case .classic(let model): ClassicGameView(model: model, onExit: onExit)
        case .connect(let model): ConnectGameView(model: model, onExit: onExit)
        case .drop(let model): DropGameView(model: model, onExit: onExit)
        }
    }
}

/// Sabit uygulama bilgileri.
enum AppInfo {
    /// Geri bildirim adresi. Boş bırakılırsa Ayarlar'da yalnızca "Uygulamayı değerlendir" görünür.
    static let feedbackEmail: String? = nil
}

extension View {
    /// Tema ve dil ayarlarını görünüm ağacına uygular.
    func themed(by settings: AppSettings) -> some View {
        modifier(ThemeModifier(settings: settings))
    }
}

private struct ThemeModifier: ViewModifier {
    let settings: AppSettings

    func body(content: Content) -> some View {
        content
            .environment(\.mergeBackgroundStyle, settings.theme == .midnight ? .midnight : .standard)
            .environment(\.locale, settings.language.localeIdentifier.map(Locale.init(identifier:)) ?? .autoupdatingCurrent)
            .preferredColorScheme(settings.theme.isDark ? .dark : .light)
    }
}
