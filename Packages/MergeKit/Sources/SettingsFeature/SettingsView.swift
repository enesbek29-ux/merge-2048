import DesignSystem
import Foundation
import Persistence
import Preferences
import Progression
import StoreKit
import SwiftUI

/// Ayarlar sekmesi.
public struct SettingsView: View {
    @Bindable private var settings: AppSettings
    private let records: any RecordStoring
    private let achievements: AchievementCenter
    private let dailyGoal: DailyGoalTracker
    /// Geri bildirim e-postası; boşsa yalnızca "Uygulamayı değerlendir" gösterilir.
    private let feedbackEmail: String?

    @State private var confirmReset = false
    @State private var didReset = false
    @Environment(\.requestReview) private var requestReview

    public init(
        settings: AppSettings,
        records: any RecordStoring,
        achievements: AchievementCenter,
        dailyGoal: DailyGoalTracker,
        feedbackEmail: String? = nil
    ) {
        self.settings = settings
        self.records = records
        self.achievements = achievements
        self.dailyGoal = dailyGoal
        self.feedbackEmail = feedbackEmail
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $settings.soundEnabled) {
                        Label("Sound Effects", systemImage: "speaker.wave.2.fill")
                    }
                    .accessibilityIdentifier("settings.sound")
                    Toggle(isOn: $settings.hapticsEnabled) {
                        Label("Haptics", systemImage: "iphone.radiowaves.left.and.right")
                    }
                    .accessibilityIdentifier("settings.haptics")
                    Toggle(isOn: $settings.gameCenterEnabled) {
                        Label("Game Center Leaderboards", systemImage: "list.number")
                    }
                    .accessibilityIdentifier("settings.gameCenter")
                } header: {
                    Text("Game")
                }

                Section {
                    Picker(selection: $settings.theme) {
                        Text("Warm").tag(AppTheme.warm)
                        Text("Dark").tag(AppTheme.dark)
                        Text("Midnight (OLED)").tag(AppTheme.midnight)
                    } label: {
                        Label("Theme", systemImage: "moon.fill")
                    }
                    Picker(selection: $settings.language) {
                        Text("System").tag(AppLanguage.system)
                        Text(verbatim: "English").tag(AppLanguage.english)
                        Text(verbatim: "Türkçe").tag(AppLanguage.turkish)
                    } label: {
                        Label("Language", systemImage: "globe")
                    }
                    .accessibilityIdentifier("settings.language")
                } header: {
                    Text("Appearance")
                }

                Section {
                    NavigationLink { RulesView(mode: .classic) } label: { Label("Classic 2048", systemImage: "square.grid.2x2.fill") }
                    NavigationLink { RulesView(mode: .connect) } label: { Label("Connect 2248", systemImage: "point.3.connected.trianglepath.dotted") }
                    NavigationLink { RulesView(mode: .drop) } label: { Label("Drop Mode", systemImage: "circle.bottomhalf.filled") }
                } header: {
                    Text("How to Play")
                }

                Section {
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label("Reset Statistics", systemImage: "trash")
                    }
                    .accessibilityIdentifier("settings.reset")
                } header: {
                    Text("Data")
                } footer: {
                    Text("Deletes game history, best scores, achievements and daily progress. Saved games are kept.")
                }

                Section {
                    NavigationLink { PrivacyView() } label: { Label("Privacy", systemImage: "hand.raised.fill") }
                    Button {
                        requestReview()
                    } label: {
                        Label("Rate MERGE 2048", systemImage: "star.bubble.fill")
                    }
                    if let feedbackEmail, let url = URL(string: "mailto:\(feedbackEmail)?subject=MERGE%202048") {
                        Link(destination: url) {
                            Label("Send Feedback", systemImage: "envelope.fill")
                        }
                    }
                    LabeledContent {
                        Text(verbatim: AppVersion.current)
                            .foregroundStyle(MergeColor.textSecondary)
                    } label: {
                        Label("Version", systemImage: "info.circle.fill")
                    }
                } header: {
                    Text("About")
                }
            }
            .scrollContentBackground(.hidden)
            .background(MergeBackground())
            .tint(MergeColor.accent)
            .navigationTitle(Text("Settings"))
            .mergeNavigationChrome()
            .confirmationDialog("Reset all statistics?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive, action: reset)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This cannot be undone.")
            }
            .alert("Statistics reset", isPresented: $didReset) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func reset() {
        records.removeAll()
        achievements.reset()
        dailyGoal.reset()
        didReset = true
    }
}

/// Uygulama sürümü ("1.0 (1)").
public enum AppVersion {
    public static var current: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
