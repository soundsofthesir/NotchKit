import SwiftUI

/// Renders proxy/tunnel Toolbox plugins as compact toggleable cards.
struct ProxyView: View {

    @Environment(ToolboxManager.self) private var manager

    private var proxyTools: [ToolRuntime] {
        manager.tools(matching: ToolboxManager.proxyToolIDs)
    }

    var body: some View {
        if proxyTools.isEmpty {
            emptyState
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(proxyTools) { tool in
                        ToolCardView(tool: tool)
                    }
                }
                .padding(6)
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "network.badge.shield.half.filled")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text("No proxy tools found")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
            Text("Add plugins to ~/Library/Application Support/Toolbox/plugins/")
                .font(.system(size: 8))
                .foregroundStyle(.white.opacity(0.25))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
