import SwiftUI

struct QuickTogglesView: View {

    @Environment(QuickTogglesManager.self) private var manager

    private let columns = [
        GridItem(.adaptive(minimum: 56, maximum: 64), spacing: 6)
    ]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(manager.enabledToggles) { item in
                    itemButton(item)
                }
            }
            .padding(6)
        }
    }

    @ViewBuilder
    private func itemButton(_ item: QuickToggleID) -> some View {
        let isOn = manager.isOn(item)
        let icon = resolveIcon(item, isOn: isOn)
        let label = resolveLabel(item, isOn: isOn)
        let tint = resolveTint(item)

        Button { manager.toggle(item) } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(isOn ? .white : .white.opacity(0.4))
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isOn ? tint.opacity(0.4) : .white.opacity(0.08))
                    )

                Text(label)
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .buttonStyle(WidgetButtonStyle())
    }

    private func resolveIcon(_ item: QuickToggleID, isOn: Bool) -> String {
        switch item {
        case .darkMode:    return isOn ? "moon.fill" : "sun.max.fill"
        case .wifi:        return isOn ? "wifi" : "wifi.slash"
        case .bluetooth:   return isOn ? "wave.3.right" : "wave.3.right.circle"
        case .hiddenFiles: return isOn ? "eye" : "eye.slash"
        default:           return item.icon
        }
    }

    private func resolveLabel(_ item: QuickToggleID, isOn: Bool) -> String {
        switch item {
        case .darkMode: return isOn ? "Dark" : "Light"
        default:        return item.label
        }
    }

    private func resolveTint(_ item: QuickToggleID) -> Color {
        switch item.tint {
        case "orange": .orange
        case "green":  .green
        default:       .blue
        }
    }
}
