import AppKit
import Foundation

/// Represents a single file in the tray.
struct TrayFile: Identifiable, Equatable, Hashable {
    let id = UUID()
    let url: URL
    let name: String
    let icon: NSImage
    let fileSize: Int64
    let isDirectory: Bool

    init(url: URL) {
        self.url = url
        self.name = url.lastPathComponent
        self.icon = NSWorkspace.shared.icon(forFile: url.path)
        self.icon.size = NSSize(width: 32, height: 32)

        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        self.isDirectory = isDir.boolValue

        if isDir.boolValue {
            self.fileSize = 0
        } else {
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            self.fileSize = attrs?[.size] as? Int64 ?? 0
        }
    }

    var fileSizeString: String {
        if isDirectory { return "Folder" }
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    static func == (lhs: TrayFile, rhs: TrayFile) -> Bool { lhs.url == rhs.url }
    func hash(into hasher: inout Hasher) { hasher.combine(url) }
}
