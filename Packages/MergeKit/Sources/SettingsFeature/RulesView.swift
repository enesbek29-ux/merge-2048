import DesignSystem
import SwiftUI

/// Bir modun kuralları.
public struct RulesView: View {
    public enum Mode: Sendable { case classic, connect, drop }

    let mode: Mode

    public init(mode: Mode) {
        self.mode = mode
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                    HStack(alignment: .top, spacing: Spacing.s) {
                        Text(verbatim: "\(index + 1)")
                            .font(MergeFont.headline)
                            .foregroundStyle(MergeColor.textPrimary)
                            .frame(width: 30, height: 30)
                            .background(MergeColor.accent.opacity(0.25), in: Circle())
                        Text(rule)
                            .font(MergeFont.body)
                            .foregroundStyle(MergeColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(Spacing.l)
            .frame(maxWidth: .infinity)
        }
        .background(MergeBackground())
        .navigationTitle(title)
        .mergeNavigationChrome()
    }

    private var title: Text {
        switch mode {
        case .classic: Text("Classic 2048")
        case .connect: Text("Connect 2248")
        case .drop: Text("Drop Mode")
        }
    }

    private var rules: [LocalizedStringKey] {
        switch mode {
        case .classic:
            [
                "Swipe up, down, left or right to slide every tile.",
                "Two tiles with the same number merge into one when they touch.",
                "After every move a new 2 or 4 appears.",
                "Reach the 2048 tile to win. You can keep playing for a higher score.",
                "The game ends when the board is full and no move is possible.",
            ]
        case .connect:
            [
                "Drag across neighbouring tiles with the same number, in any of eight directions.",
                "Release to merge them: the result is double the number and appears on the last tile.",
                "Longer chains give bonus points.",
                "Tiles above fall down and new tiles fill the board from the top.",
                "The game ends when no two matching tiles are next to each other.",
            ]
        case .drop:
            [
                "Drag across the board to aim, lift your finger to drop the block.",
                "Blocks with the same number merge when they touch, and merges can chain.",
                "Each merge in a chain earns more points than the last.",
                "Keep the stack below the dashed line: a block that stays above it too long ends the game.",
                "Reach a 2048 block to win.",
            ]
        }
    }
}

/// Gizlilik açıklaması.
public struct PrivacyView: View {
    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Label("No data collected", systemImage: "checkmark.shield.fill")
                    .font(MergeFont.headline)
                    .foregroundStyle(MergeColor.accentSecondary)
                Text("MERGE 2048 works offline. It has no ads, no accounts of its own, no analytics and no tracking.")
                Text("Your games, statistics and settings are stored only on this device.")
                Text("If you are signed in to Game Center, your best score in each mode is sent to Apple's Game Center so it can appear on the leaderboards. You can turn this off in Settings.")
                Text("Deleting the app removes all of its data.")
            }
            .font(MergeFont.body)
            .foregroundStyle(MergeColor.textPrimary)
            .frame(maxWidth: 640, alignment: .leading)
            .padding(Spacing.l)
            .frame(maxWidth: .infinity)
        }
        .background(MergeBackground())
        .navigationTitle(Text("Privacy"))
        .mergeNavigationChrome()
    }
}
