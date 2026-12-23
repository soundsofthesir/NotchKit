import AppKit
import Foundation
import Observation

@Observable
final class ColorPickerManager {

    struct ColorEntry: Identifiable, Codable {
        let id: UUID
        let hex: String
        let r: Int, g: Int, b: Int
        let date: Date
    }

    var history: [ColorEntry] = []
    var isPicking = false
    private static let storageKey = "colorPickerHistory"

    func start() { load() }
    func stop() {}

    func pickColor() {
        isPicking = true
        NSColorSampler().show { [weak self] color in
            DispatchQueue.main.async {
                self?.isPicking = false
                guard let color = color?.usingColorSpace(.sRGB) else { return }
                let r = Int(color.redComponent * 255)
                let g = Int(color.greenComponent * 255)
                let b = Int(color.blueComponent * 255)
                let hex = String(format: "#%02X%02X%02X", r, g, b)
                let entry = ColorEntry(id: UUID(), hex: hex, r: r, g: g, b: b, date: Date())
                self?.history.insert(entry, at: 0)
                if (self?.history.count ?? 0) > 20 {
                    self?.history = Array(self?.history.prefix(20) ?? [])
                }
                self?.save()
                // Copy to clipboard
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(hex, forType: .string)
            }
        }
    }

    func removeEntry(_ id: UUID) {
        history.removeAll { $0.id == id }
        save()
    }

    func clearHistory() {
        history.removeAll()
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([ColorEntry].self, from: data) else { return }
        history = decoded
    }
}
