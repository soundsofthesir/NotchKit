import AppKit
import Observation
import os

/// Manages macOS Shortcuts discovery and execution.
/// Runs shortcuts via the `shortcuts` CLI command.
@Observable
final class ShortcutsManager {

    struct ShortcutInfo: Identifiable, Equatable {
        let name: String
        var id: String { name }
    }

    var availableShortcuts: [ShortcutInfo] = []
    var selectedShortcuts: [String] = [] {
        didSet { persist() }
    }
    var isRunning: String? = nil

    // MARK: - Lifecycle

    func start() {
        loadSelectedShortcuts()
        fetchAvailableShortcuts()
    }

    // MARK: - Fetch

    func fetchAvailableShortcuts() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Shell.run(executable: "/usr/bin/shortcuts", args: ["list"], timeout: 5)
            guard !result.timedOut, result.exit == 0 else { return }
            let names = result.output.components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            DispatchQueue.main.async {
                self?.availableShortcuts = names.map { ShortcutInfo(name: $0) }
                Logger.widget.info("Found \(names.count) shortcuts")
            }
        }
    }

    // MARK: - Run

    func runShortcut(name: String) {
        guard isRunning == nil else { return }
        isRunning = name
        Logger.widget.info("Running shortcut: \(name)")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            task.arguments = ["run", name]
            task.standardOutput = FileHandle.nullDevice
            task.standardError = FileHandle.nullDevice

            do {
                try task.run()
                task.waitUntilExit()

                DispatchQueue.main.async {
                    self?.isRunning = nil
                    if task.terminationStatus != 0 {
                        Logger.widget.warning("Shortcut '\(name)' exited with status \(task.terminationStatus)")
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self?.isRunning = nil
                    Logger.widget.error("Failed to run shortcut '\(name)': \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - Selection

    func toggleSelection(_ name: String) {
        if selectedShortcuts.contains(name) {
            selectedShortcuts.removeAll { $0 == name }
        } else {
            selectedShortcuts.append(name)
        }
    }

    // MARK: - Persistence

    private static let key = "selectedShortcuts"

    private func loadSelectedShortcuts() {
        selectedShortcuts = UserDefaults.standard.stringArray(forKey: Self.key) ?? []
    }

    private func persist() {
        UserDefaults.standard.set(selectedShortcuts, forKey: Self.key)
    }
}
