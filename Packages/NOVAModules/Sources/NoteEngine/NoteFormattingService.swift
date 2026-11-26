import Foundation

public enum MarkdownSnippet: String, CaseIterable, Identifiable, Sendable {
    case heading1
    case heading2
    case bulletList
    case checklist
    case quote
    case codeBlock
    case divider

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .heading1: return "H1"
        case .heading2: return "H2"
        case .bulletList: return "Bullet"
        case .checklist: return "Task"
        case .quote: return "Quote"
        case .codeBlock: return "Code"
        case .divider: return "Rule"
        }
    }

    public var systemImage: String {
        switch self {
        case .heading1: return "textformat.size.larger"
        case .heading2: return "textformat.size"
        case .bulletList: return "list.bullet"
        case .checklist: return "checklist"
        case .quote: return "text.quote"
        case .codeBlock: return "chevron.left.forwardslash.chevron.right"
        case .divider: return "minus"
        }
    }

    public var templateText: String {
        switch self {
        case .heading1: return "# "
        case .heading2: return "## "
        case .bulletList: return "- "
        case .checklist: return "- [ ] "
        case .quote: return "> "
        case .codeBlock: return "```\n\n```"
        case .divider: return "---"
        }
    }
}

/// Stateless utilities for Markdown editing, plain-text indexing, and Vietnamese-aware word statistics.
public enum NoteFormattingService: Sendable {
    public static func appendSnippet(_ snippet: MarkdownSnippet, to existingText: String) -> String {
        if existingText.isEmpty {
            return snippet.templateText
        }
        let needsNewline = !existingText.hasSuffix("\n")
        return existingText + (needsNewline ? "\n" : "") + snippet.templateText
    }

    /// Strips common Markdown syntax tokens to produce clean searchable plain text.
    public static func stripMarkdownToPlainText(_ markdown: String) -> String {
        var result = markdown
        // Remove fenced code delimiters
        result = result.replacingOccurrences(of: "```", with: "")
        // Convert markdown links [label](url) -> label
        if let linkRegex = try? NSRegularExpression(pattern: #"\[([^\]]+)\]\([^\)]+\)"#) {
            let range = NSRange(result.startIndex..., in: result)
            result = linkRegex.stringByReplacingMatches(in: result, range: range, withTemplate: "$1")
        }
        // Remove leading heading/list/quote markers per line
        let cleanedLines = result.components(separatedBy: .newlines).map { line -> String in
            var s = line.trimmingCharacters(in: .whitespaces)
            while s.hasPrefix("#") || s.hasPrefix(">") || s.hasPrefix("-") || s.hasPrefix("*") {
                if s.hasPrefix("- [ ] ") {
                    s = String(s.dropFirst(6))
                } else if s.hasPrefix("- [x] ") || s.hasPrefix("- [X] ") {
                    s = String(s.dropFirst(6))
                } else {
                    s = String(s.dropFirst()).trimmingCharacters(in: .whitespaces)
                }
            }
            return s
        }
        result = cleanedLines.joined(separator: "\n")
        result = result.replacingOccurrences(of: "**", with: "")
        result = result.replacingOccurrences(of: "__", with: "")
        result = result.replacingOccurrences(of: "`", with: "")
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Counts words accurately across Latin, Vietnamese diacritics, and CJK whitespace boundaries.
    public static func wordCount(of text: String) -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        var count = 0
        trimmed.enumerateSubstrings(in: trimmed.startIndex..<trimmed.endIndex, options: [.byWords, .localized]) { _, _, _, _ in
            count += 1
        }
        return count
    }

    public static func estimatedReadingMinutes(for text: String, wordsPerMinute: Int = 200) -> Int {
        let words = wordCount(of: text)
        guard words > 0 else { return 0 }
        return max(1, Int(ceil(Double(words) / Double(max(1, wordsPerMinute)))))
    }
}
