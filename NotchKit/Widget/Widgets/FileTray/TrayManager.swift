import AppKit
import Observation
import UniformTypeIdentifiers
import os

/// Manages files in the tray. Supports drag-in, drag-out, AirDrop,
/// open, reveal, and file monitoring.
@Observable
final class TrayManager {

    var files: [TrayFile] = []

    var isEmpty: Bool { files.isEmpty }
    var fileCount: Int { files.count }

    // MARK: - Add / Remove

    func addFiles(urls: [URL]) {
        for url in urls {
            guard !files.contains(where: { $0.url == url }) else { continue }
            let file = TrayFile(url: url)
            files.append(file)
            Logger.widget.info("Tray: added \(file.name) (\(file.fileSizeString))")
        }
    }

    func removeFile(_ file: TrayFile) {
        files.removeAll { $0.id == file.id }
    }

    func clearAll() {
        files.removeAll()
        Logger.widget.info("Tray: cleared")
    }

    // MARK: - Actions

    func openFile(_ file: TrayFile) {
        NSWorkspace.shared.open(file.url)
    }

    func revealInFinder(_ file: TrayFile) {
        NSWorkspace.shared.activateFileViewerSelecting([file.url])
    }

    func shareViaAirDrop(_ trayFiles: [TrayFile]) {
        let urls = trayFiles.map(\.url)
        guard !urls.isEmpty else { return }
        if let airdrop = NSSharingService(named: .sendViaAirDrop) {
            airdrop.perform(withItems: urls)
        } else {
            Logger.widget.warning("AirDrop not available")
        }
    }

    func shareAll(from view: NSView) {
        let urls = files.map(\.url)
        guard !urls.isEmpty else { return }
        let picker = NSSharingServicePicker(items: urls)
        picker.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
    }

    /// Get NSPasteboardItem array for dragging files OUT of the tray.
    func pasteboardItems(for trayFiles: [TrayFile]) -> [NSPasteboardItem] {
        trayFiles.map { file in
            let item = NSPasteboardItem()
            item.setString(file.url.absoluteString, forType: .fileURL)
            return item
        }
    }
}
