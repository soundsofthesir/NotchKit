import SwiftUI

/// Claude Code usage monitor — the account's real 5-hour rate-limit usage
/// (same figure Claude Code's own statusline / `/usage` show), with a red
/// state past the configurable threshold.
struct ClaudeUsageWidget: NookWidget {

    let manager: ClaudeUsageManager

    var identifier: WidgetIdentifier { .claudeUsage }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        ClaudeUsageView()
            .environment(manager)
    }

    func settingsView() -> some View {
        ClaudeUsageSettingsView()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        // Quiet until usage is worth glancing at, and while data is stale
        // (no recent session) -- always visible once critical and fresh.
        let fraction = manager.usageFraction
        let critical = fraction >= ClaudeUsageDefaults.redThresholdFraction
        if manager.isAvailable && !manager.isStale && (critical || fraction >= 0.5) {
            HStack(spacing: 3) {
                Image(systemName: "sparkles")
                    .font(.system(size: 7))
                    .foregroundStyle((critical ? Color.red : .orange).opacity(0.8))
                Text("\(Int(fraction * 100))%")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(critical ? Color.red : .white.opacity(0.6))
            }
        }
    }

    func onActivate() { manager.start() }

    // Deliberately no stop() on deactivate: the manager also feeds the notch
    // usage line, whose lifetime AppState owns.
    func onDeactivate() {}
}

// MARK: - Settings

struct ClaudeUsageSettingsView: View {

    @AppStorage(ClaudeUsageDefaults.redThreshold) private var redThresholdPercent: Double = 85

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Red at")
                Slider(value: $redThresholdPercent, in: 50...100, step: 5)
                Text("\(Int(redThresholdPercent))%")
                    .monospacedDigit()
                    .frame(width: 40, alignment: .trailing)
            }

            Text("Shows the real 5-hour rate-limit usage Claude Code itself reports — the same figure as its statusline / \(String("/usage")). Requires the statusline hook in ~/.claude/statusline-command.sh to be active; the number updates whenever any Claude Code session (in any project) renders its statusline.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
