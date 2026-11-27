import Foundation

/// One block of a note's Markdown. Inline styling (bold, italic, `code`, links)
/// stays inside the text and is rendered by the app.
public enum MarkdownBlock: Hashable, Sendable {
    case heading(level: Int, text: String)
    case bullet(text: String, indent: Int)
    case numbered(number: Int, text: String, indent: Int)
    /// A `- [ ]` / `- [x]` checklist item. `line` is its line index in the source, for toggling.
    case task(isDone: Bool, text: String, indent: Int, line: Int)
    case quote(String)
    case code(String)
    case rule
    case paragraph(String)
}

/// A small block-level Markdown parser for notes: headings, lists, checklists,
/// quotes, fenced code and horizontal rules.
public enum Markdown {
    public static func blocks(_ text: String) -> [MarkdownBlock] {
        let lines = splitLines(text)
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var quote: [String] = []
        var i = 0

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: "\n"))); paragraph = [] }
            if !quote.isEmpty { blocks.append(.quote(quote.joined(separator: "\n"))); quote = [] }
        }

        while i < lines.count {
            let raw = lines[i]
            let trimmed = raw.trimmingCharacters(in: .whitespaces)

            // Fenced code: everything up to the closing ``` (or the end) is kept as is.
            if trimmed.hasPrefix("```") {
                flush()
                var code: [String] = []
                i += 1
                while i < lines.count, !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    code.append(lines[i]); i += 1
                }
                blocks.append(.code(code.joined(separator: "\n")))
                i += 1
                continue
            }

            if trimmed.isEmpty { flush(); i += 1; continue }

            if let q = stripPrefix(trimmed, ">") {
                if !paragraph.isEmpty { flush() }
                quote.append(q.trimmingCharacters(in: .whitespaces))
                i += 1
                continue
            }
            if !quote.isEmpty { flush() }

            if let block = lineBlock(raw: raw, trimmed: trimmed, line: i) {
                flush()
                blocks.append(block)
            } else {
                paragraph.append(trimmed)
            }
            i += 1
        }
        flush()
        return blocks
    }

    /// Ticks or unticks the checklist item on `line`. Other text is left untouched.
    public static func toggleTask(in text: String, line: Int) -> String {
        var lines = splitLines(text)
        guard lines.indices.contains(line) else { return text }
        let l = lines[line]
        for (from, to) in [("[ ]", "[x]"), ("[x]", "[ ]"), ("[X]", "[ ]")] {
            if let r = l.range(of: from), isTaskLine(l) {
                lines[line] = l.replacingCharacters(in: r, with: to)
                return lines.joined(separator: "\n")
            }
        }
        return text
    }

    // MARK: Helpers

    private static func splitLines(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.hasSuffix("\r") ? String(line.dropLast()) : String(line)
        }
    }

    private static func indentLevel(_ raw: String) -> Int {
        var spaces = 0
        for c in raw {
            if c == " " { spaces += 1 } else if c == "\t" { spaces += 2 } else { break }
        }
        return spaces / 2
    }

    private static func stripPrefix(_ s: String, _ prefix: String) -> String? {
        s.hasPrefix(prefix) ? String(s.dropFirst(prefix.count)) : nil
    }

    private static func isTaskLine(_ raw: String) -> Bool {
        let t = raw.trimmingCharacters(in: .whitespaces)
        return ["- [ ] ", "- [x] ", "- [X] ", "* [ ] ", "* [x] ", "* [X] "].contains { t.hasPrefix($0) }
            || ["- [ ]", "- [x]", "- [X]", "* [ ]", "* [x]", "* [X]"].contains(t)
    }

    private static func lineBlock(raw: String, trimmed t: String, line: Int) -> MarkdownBlock? {
        // Heading: 1–6 '#' then a space.
        let hashes = t.prefix { $0 == "#" }.count
        if (1...6).contains(hashes), t.count == hashes || t.dropFirst(hashes).first == " " {
            return .heading(level: hashes, text: t.dropFirst(hashes).trimmingCharacters(in: .whitespaces))
        }

        // Rule: three or more of the same -, * or _ (spaces allowed).
        let compact = t.filter { $0 != " " }
        if compact.count >= 3, let c = compact.first, "-*_".contains(c), compact.allSatisfy({ $0 == c }) {
            return .rule
        }

        let indent = indentLevel(raw)

        if isTaskLine(raw) {
            let done = t.dropFirst(2).hasPrefix("[x]") || t.dropFirst(2).hasPrefix("[X]")
            return .task(isDone: done, text: t.dropFirst(5).trimmingCharacters(in: .whitespaces),
                         indent: indent, line: line)
        }

        for marker in ["- ", "* ", "+ "] {
            if let rest = stripPrefix(t, marker) {
                return .bullet(text: rest.trimmingCharacters(in: .whitespaces), indent: indent)
            }
        }

        let digits = t.prefix { $0.isNumber }
        if !digits.isEmpty, digits.count <= 9, let n = Int(digits) {
            let rest = t.dropFirst(digits.count)
            if rest.hasPrefix(". ") || rest.hasPrefix(") ") {
                return .numbered(number: n, text: rest.dropFirst(2).trimmingCharacters(in: .whitespaces),
                                 indent: indent)
            }
        }
        return nil
    }
}
