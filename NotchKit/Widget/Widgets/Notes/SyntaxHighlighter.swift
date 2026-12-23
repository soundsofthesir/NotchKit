import AppKit

/// Regex-based syntax highlighter for code mode. Zero dependencies.
/// Supports Swift, Python, JavaScript, JSON, and Markdown.
/// Applied as NSAttributedString coloring on NSTextView content.
enum SyntaxHighlighter {

    struct Theme {
        let keyword: NSColor
        let string: NSColor
        let number: NSColor
        let comment: NSColor
        let type: NSColor
        let function: NSColor
        let `default`: NSColor
        let background: NSColor

        static let dark = Theme(
            keyword: NSColor(red: 0.78, green: 0.41, blue: 0.83, alpha: 1),  // purple
            string: NSColor(red: 0.89, green: 0.44, blue: 0.37, alpha: 1),   // red-orange
            number: NSColor(red: 0.82, green: 0.73, blue: 0.40, alpha: 1),   // yellow
            comment: NSColor(red: 0.45, green: 0.50, blue: 0.55, alpha: 1),  // gray
            type: NSColor(red: 0.35, green: 0.75, blue: 0.80, alpha: 1),     // cyan
            function: NSColor(red: 0.40, green: 0.70, blue: 0.95, alpha: 1), // blue
            default: NSColor.white.withAlphaComponent(0.9),
            background: .clear
        )
    }

    /// Apply syntax highlighting to an NSTextView's text storage.
    static func highlight(_ textStorage: NSTextStorage, theme: Theme = .dark) {
        let text = textStorage.string
        let fullRange = NSRange(location: 0, length: text.utf16.count)
        let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)

        // Reset to default
        textStorage.beginEditing()
        textStorage.addAttributes([
            .foregroundColor: theme.default,
            .font: font
        ], range: fullRange)

        // Comments (// and /* */ and #)
        applyPattern(#"//[^\n]*"#, color: theme.comment, to: textStorage, in: text)
        applyPattern(#"/\*[\s\S]*?\*/"#, color: theme.comment, to: textStorage, in: text)
        applyPattern(#"(?m)^#[^\n]*"#, color: theme.comment, to: textStorage, in: text)

        // Strings (double and single quoted)
        applyPattern(#""[^"\\]*(?:\\.[^"\\]*)*""#, color: theme.string, to: textStorage, in: text)
        applyPattern(#"'[^'\\]*(?:\\.[^'\\]*)*'"#, color: theme.string, to: textStorage, in: text)
        applyPattern(#"`[^`]*`"#, color: theme.string, to: textStorage, in: text)

        // Numbers
        applyPattern(#"\b\d+\.?\d*\b"#, color: theme.number, to: textStorage, in: text)

        // Keywords (Swift/JS/Python common set)
        let keywords = [
            "func", "var", "let", "if", "else", "for", "while", "return", "import",
            "class", "struct", "enum", "protocol", "extension", "guard", "switch",
            "case", "default", "break", "continue", "throw", "throws", "try", "catch",
            "async", "await", "self", "super", "init", "deinit", "nil", "true", "false",
            "public", "private", "internal", "open", "fileprivate", "static", "final",
            "override", "mutating", "nonmutating", "lazy", "weak", "unowned",
            "def", "class", "from", "import", "as", "in", "is", "not", "and", "or",
            "None", "True", "False", "with", "yield", "lambda", "pass", "raise",
            "const", "function", "new", "this", "typeof", "instanceof", "void",
            "export", "require", "module", "undefined", "null"
        ]
        let keywordPattern = "\\b(" + keywords.joined(separator: "|") + ")\\b"
        applyPattern(keywordPattern, color: theme.keyword, to: textStorage, in: text)

        // Types (capitalized words)
        applyPattern(#"\b[A-Z][a-zA-Z0-9]+\b"#, color: theme.type, to: textStorage, in: text)

        // Function calls
        applyPattern(#"\b[a-zA-Z_]\w*(?=\s*\()"#, color: theme.function, to: textStorage, in: text)

        textStorage.endEditing()
    }

    private static func applyPattern(_ pattern: String, color: NSColor, to storage: NSTextStorage, in text: String) {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return }
        let range = NSRange(location: 0, length: text.utf16.count)
        for match in regex.matches(in: text, range: range) {
            storage.addAttribute(.foregroundColor, value: color, range: match.range)
        }
    }
}
