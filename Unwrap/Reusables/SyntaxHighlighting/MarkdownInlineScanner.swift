//
//  MarkdownInlineScanner.swift
//  Unwrap
//

nonisolated struct MarkdownInlineScanner {
    let text: Substring
    private var result = [SyntaxToken]()
    private var openers = [Character: [Substring]]()
    private var lastBackticks: [Int: String.Index]?

    init(text: Substring) {
        self.text = text
    }

    mutating func tokens() -> [SyntaxToken] {
        var remaining = text
        var brackets = 0

        while let first = remaining.first {
            let start = remaining.startIndex
            switch first {
            case "\\":
                remaining = remaining.dropFirst(2)
            case "`":
                let run = remaining.prefix { $0 == "`" }
                if let end = codeEnd(after: run) {
                    result.append(MarkdownSyntaxGrammar.token(.code, text[start..<end]))
                    remaining = text[end...]
                } else {
                    remaining = text[run.endIndex...]
                }
            case "*", "_":
                let run = remaining.prefix { $0 == first }
                emphasis(run, marker: first)
                remaining = text[run.endIndex...]
            case "<":
                if remaining.hasPrefix("<!--") {
                    let end = remaining.dropFirst(4).firstRange(of: "-->")?.upperBound ?? text.endIndex
                    result.append(MarkdownSyntaxGrammar.token(.comment, text[start..<end]))
                    remaining = text[end...]
                } else if let link = MarkdownLink.autolink(remaining) {
                    result.append(MarkdownSyntaxGrammar.token(.string, link))
                    remaining = text[link.endIndex...]
                } else {
                    remaining = remaining.dropFirst()
                }
            case "[":
                brackets += 1
                remaining = remaining.dropFirst()
            case "]" where brackets > 0:
                brackets -= 1
                if remaining.hasPrefix("]("), let link = MarkdownLink(remaining.dropFirst(2)) {
                    result.append(contentsOf: link.tokens)
                    remaining = text[link.end...]
                } else {
                    remaining = remaining.dropFirst()
                }
            default:
                remaining = remaining.dropFirst()
            }
        }

        return result
    }

    /// A backtick run can close only another run of exactly the same length.
    /// After the first failed scan, every later search can skip known misses.
    private mutating func codeEnd(after run: Substring) -> String.Index? {
        let width = run.count
        if let lastBackticks, (lastBackticks[width] ?? text.startIndex) < run.endIndex {
            return nil
        }

        var seen = [Int: String.Index]()
        var remaining = text[run.endIndex...]
        while let start = remaining.firstIndex(of: "`") {
            let candidate = remaining[start...].prefix { $0 == "`" }
            if candidate.count == width { return candidate.endIndex }
            seen[candidate.count] = start
            remaining = text[candidate.endIndex...]
        }
        lastBackticks = seen
        return nil
    }

    private mutating func emphasis(_ run: Substring, marker: Character) {
        let before = text[..<run.startIndex].last ?? " "
        let after = text[run.endIndex...].first ?? " "
        let punctuationBefore = before.isPunctuation || before.isSymbol
        let punctuationAfter = after.isPunctuation || after.isSymbol

        // Underscores, unlike asterisks, cannot open or close inside a word.
        let left = !after.isWhitespace && (!punctuationAfter || before.isWhitespace || punctuationBefore)
        let right = !before.isWhitespace && (!punctuationBefore || after.isWhitespace || punctuationAfter)
        let canOpen = left && (marker == "*" || !right || punctuationBefore)
        let canClose = right && (marker == "*" || !left || punctuationAfter)

        var unused = run
        while canClose, !unused.isEmpty, let opener = openers[marker]?.last {
            // Markdown's rule of three keeps *one**two**three* nested.
            if canOpen, opener.utf8.count % 3 != 0, (opener.utf8.count + run.utf8.count) % 3 == 0 {
                break
            }
            let width = min(opener.utf8.count, unused.utf8.count)
            let start = opener.suffix(width).startIndex
            let end = unused.prefix(width).endIndex
            openers[marker]?.removeLast()
            if start > opener.startIndex {
                openers[marker]?.append(opener[..<start])
            }

            // Syntax tokens are disjoint. Keep the complete outer spelling for nesting.
            let other: Character = marker == "*" ? "_" : "*"
            while let crossed = openers[other]?.last, crossed.startIndex > start {
                openers[other]?.removeLast()
            }
            while let inner = result.last, inner.range.lowerBound > start {
                result.removeLast()
            }
            result.append(MarkdownSyntaxGrammar.token(width > 1 ? .bold : .italic, text[start..<end]))
            unused = unused[end...]
        }
        if canOpen, !unused.isEmpty {
            openers[marker, default: []].append(unused)
        }
    }
}
