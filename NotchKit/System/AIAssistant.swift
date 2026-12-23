import Foundation
import Observation
import os

/// On-device AI assistant using Apple's Foundation Models framework (macOS Tahoe).
/// Provides smart features: note search, clipboard summarization, natural language commands.
///
/// Gracefully degrades on older macOS versions -- all methods return nil when unavailable.
@Observable
final class AIAssistant {

    var isAvailable: Bool = false
    var isProcessing: Bool = false

    func start() {
        // Check if Foundation Models framework is available (macOS 26+)
        if #available(macOS 26.0, *) {
            isAvailable = true
            Logger.app.info("AI Assistant available (Foundation Models)")
        } else {
            isAvailable = false
            Logger.app.info("AI Assistant not available (requires macOS Tahoe)")
        }
    }

    /// Summarize text content (clipboard items, notes).
    func summarize(_ text: String) async -> String? {
        guard isAvailable, !text.isEmpty else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        if #available(macOS 26.0, *) {
            return await summarizeWithFoundationModels(text)
        }
        return nil
    }

    /// Search notes by natural language query.
    func searchNotes(query: String, notes: [String]) async -> [Int] {
        guard isAvailable else { return [] }
        isProcessing = true
        defer { isProcessing = false }

        // Simple keyword search fallback
        let queryWords = query.lowercased().components(separatedBy: .whitespaces)
        return notes.indices.filter { index in
            let noteText = notes[index].lowercased()
            return queryWords.allSatisfy { noteText.contains($0) }
        }
    }

    /// Parse a natural language command.
    func parseCommand(_ input: String) -> ParsedCommand? {
        let lower = input.lowercased().trimmingCharacters(in: .whitespaces)

        // Simple rule-based parsing (works without AI too)
        if lower.contains("play") || lower.contains("resume") {
            return .media(.play)
        } else if lower.contains("pause") || lower.contains("stop") {
            return .media(.pause)
        } else if lower.contains("next") || lower.contains("skip") {
            return .media(.next)
        } else if lower.contains("previous") || lower.contains("back") {
            return .media(.previous)
        } else if lower.contains("open") || lower.contains("show") {
            return .nook(.open)
        } else if lower.contains("close") || lower.contains("hide") {
            return .nook(.close)
        } else if lower.contains("timer") || lower.contains("pomodoro") || lower.contains("focus") {
            return .pomodoro(.start)
        } else if lower.contains("dark mode") || lower.contains("dark") {
            return .toggle(.darkMode)
        }

        return nil
    }

    enum ParsedCommand {
        case media(MediaAction)
        case nook(NookAction)
        case pomodoro(PomodoroAction)
        case toggle(ToggleAction)

        enum MediaAction { case play, pause, next, previous }
        enum NookAction { case open, close }
        enum PomodoroAction { case start, stop }
        enum ToggleAction { case darkMode, keepAwake }
    }

    // MARK: - Foundation Models (macOS 26+)

    @available(macOS 26.0, *)
    private func summarizeWithFoundationModels(_ text: String) async -> String? {
        // Foundation Models API will be used here when available.
        // For now, return a simple truncation as placeholder.
        let maxLength = 100
        if text.count <= maxLength { return text }
        return String(text.prefix(maxLength)) + "..."
    }
}
