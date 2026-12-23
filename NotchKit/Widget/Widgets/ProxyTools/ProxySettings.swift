import SwiftUI

struct ProxySettings: View {

    @Environment(ToolboxManager.self) private var manager

    private var proxyTools: [ToolRuntime] {
        manager.tools(matching: ToolboxManager.proxyToolIDs)
    }

    var body: some View {
        Form {
            Section("Proxy Plugins") {
                LabeledContent("Directory") {
                    Text(ToolboxManager.pluginsDirectory.path(percentEncoded: false))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                Button("Open in Finder") {
                    let dir = ToolboxManager.pluginsDirectory
                    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: dir.path)
                }
                .font(.system(size: 11))
            }

            // Per-tool config sections
            ForEach(proxyTools) { tool in
                if let fields = tool.manifest.config, !fields.isEmpty {
                    ToolConfigSection(tool: tool, fields: fields)
                }
            }
        }
        .formStyle(.grouped)
    }
}
