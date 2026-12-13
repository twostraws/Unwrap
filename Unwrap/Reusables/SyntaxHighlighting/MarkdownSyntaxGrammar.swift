//
//  MarkdownSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct MarkdownSyntaxGrammar: SyntaxGrammar {
    func tokens(in source: String) -> [SyntaxToken] {
        var result = [SyntaxToken]()
        var remaining = source[...]
        var paragraph: Range<String.Index>?
        var quoteMarkers = [SyntaxToken]()
        var containers = [MarkdownContainer]()

        // Inline delimiters can span soft line breaks, but never cross a block boundary.
        func finishParagraph(asTitle: Bool = false) {
            guard let range = paragraph else { return }
            var scanner = MarkdownInlineScanner(text: source[range])
            let inline = asTitle ? [Self.token(.title, source[range])] : scanner.tokens()
            // Keep continuation markers in source order. An inline span that
            // crosses a quote prefix owns the entire range, including the '>'.
            var markers = quoteMarkers[...]
            for token in inline {
                while let marker = markers.first, marker.range.lowerBound < token.range.upperBound {
                    if marker.range.upperBound <= token.range.lowerBound { result.append(marker) }
                    markers.removeFirst()
                }
                result.append(token)
            }
            result.append(contentsOf: markers)
            quoteMarkers.removeAll(keepingCapacity: true)
            paragraph = nil
        }

        while !remaining.isEmpty {
            let line = takeLine(from: &remaining)
            if line.allSatisfy(isSpace) {
                finishParagraph()
                continue
            }

            let continuation = match(containers, in: line)
            if continuation.depth < containers.count {
                finishParagraph()
                containers.removeSubrange(continuation.depth...)
            }
            var body = continuation.body
            var content = body.drop(while: isSpace)
            if isIndented(body) {
                if let start = paragraph?.lowerBound {
                    paragraph = start..<line.endIndex
                } else {
                    var end = line.endIndex
                    while !remaining.isEmpty {
                        let next = remaining.prefix { !$0.isNewline }
                        if !next.allSatisfy(isSpace) {
                            let continuation = match(containers, in: next)
                            guard continuation.depth == containers.count, isIndented(continuation.body) else { break }
                            end = next.endIndex
                        }
                        remaining = remaining[next.endIndex...].dropFirst()
                    }
                    result.append(Self.token(.code, source[line.startIndex..<end]))
                }
                continue
            }

            if let start = paragraph?.lowerBound, isHeadingUnderline(content) {
                paragraph = start..<line.endIndex
                finishParagraph(asTitle: true)
                continue
            }

            let prefix = line[..<body.startIndex]
            for index in prefix.indices where prefix[index] == ">" {
                let marker = Self.token(.keyword, prefix[index...index])
                if paragraph == nil {
                    result.append(marker)
                } else {
                    quoteMarkers.append(marker)
                }
            }

            var previousMarker: Character?
            while let marker = containerMarker(content) {
                // A long row of identical bullets only needs one check for a thematic break.
                if marker.first != previousMarker, isThematicBreak(content) { break }
                previousMarker = marker.first
                finishParagraph()
                result.append(Self.token(.keyword, marker))
                content = content[marker.endIndex...].drop(while: isSpace)
                if marker == ">" {
                    containers.append(.quote)
                } else {
                    let indent = body[..<content.startIndex].count
                    containers.append(.item(indent: indent))
                }
                body = content
            }

            if content.isEmpty || isThematicBreak(content) {
                finishParagraph()
            } else if isHeading(content) {
                finishParagraph()
                result.append(Self.token(.title, content))
            } else if let fence = openingFence(content) {
                finishParagraph()
                let end = endOfBlock(from: line.endIndex, remaining: &remaining, containers: containers) { line in
                    guard !isIndented(line) else { return false }
                    let candidate = line.drop(while: isSpace)
                    return candidate.hasPrefix(fence) && candidate.drop(while: { $0 == fence.first }).allSatisfy(isSpace)
                }
                result.append(Self.token(.code, source[fence.startIndex..<end]))
            } else if let tag = rawHTMLTag(content) {
                finishParagraph()
                let untilBlank = Self.blockTags.contains(tag)
                let closingTag = "</\(tag)>"
                var end = line.endIndex
                if untilBlank || !content.lowercased().contains(closingTag) {
                    end = endOfBlock(from: end, remaining: &remaining, containers: containers, untilBlank: untilBlank) {
                        !untilBlank && $0.lowercased().contains(closingTag)
                    }
                }
                result.append(Self.token(.code, source[content.startIndex..<end]))
            } else if content.hasPrefix("<!--"), !content.contains("-->") {
                finishParagraph()
                let end = remaining.firstRange(of: "-->")?.upperBound ?? source.endIndex
                result.append(Self.token(.comment, source[content.startIndex..<end]))
                remaining = source[end...]
            } else if paragraph == nil, let reference = MarkdownLink.definition(in: content) {
                result.append(contentsOf: reference.tokens)
            } else {
                paragraph = (paragraph?.lowerBound ?? content.startIndex)..<line.endIndex
            }
        }

        finishParagraph()
        return result
    }

    static func token(_ kind: SyntaxTokenKind, _ text: Substring) -> SyntaxToken {
        SyntaxToken(
            kind: kind,
            range: text.startIndex..<text.endIndex,
            scopes: ["source.markdown", kind.rawValue]
        )
    }

    private func takeLine(from remaining: inout Substring) -> Substring {
        let line = remaining.prefix { !$0.isNewline }
        remaining = remaining[line.endIndex...].dropFirst()
        return line
    }

    private func isSpace(_ character: Character) -> Bool {
        character == " " || character == "\t"
    }

    private func isIndented(_ line: Substring) -> Bool {
        line.hasPrefix("    ") || line.drop(while: { $0 == " " }).first == "\t"
    }

    private func isHeading(_ content: Substring) -> Bool {
        let hashes = content.prefix { $0 == "#" }
        guard (1...6).contains(hashes.count) else { return false }
        return hashes.endIndex == content.endIndex || isSpace(content[hashes.endIndex])
    }

    private func isHeadingUnderline(_ content: Substring) -> Bool {
        guard let first = content.first, first == "=" || first == "-" else { return false }
        return content.drop(while: { $0 == first }).allSatisfy(isSpace)
    }

    private func isThematicBreak(_ content: Substring) -> Bool {
        guard let first = content.first, first == "*" || first == "-" || first == "_" else { return false }
        var count = 0
        for character in content {
            if character == first {
                count += 1
            } else if !isSpace(character) {
                return false
            }
        }
        return count >= 3
    }

    private func containerMarker(_ content: Substring) -> Substring? {
        guard let first = content.first else { return nil }
        if first == ">" { return content.prefix(1) }

        let digits = content.prefix { $0.isASCII && $0.isNumber }
        let suffix = content[digits.endIndex...]
        guard let marker = suffix.first else { return nil }
        if digits.isEmpty {
            guard marker == "*" || marker == "+" || marker == "-" else { return nil }
        } else {
            guard digits.count <= 9, marker == "." || marker == ")" else { return nil }
        }

        if let next = suffix.dropFirst().first, !isSpace(next) { return nil }
        return content[...suffix.startIndex]
    }

    private func openingFence(_ line: Substring) -> Substring? {
        guard let marker = line.first, marker == "`" || marker == "~" else { return nil }
        let fence = line.prefix { $0 == marker }
        guard fence.count >= 3 else { return nil }
        if marker == "`", line[fence.endIndex...].contains("`") { return nil }
        return fence
    }

    // HTML block elements end at a blank line. Literal HTML has its own closing tag.
    private static let blockTags: Set<String> = [
        "address", "article", "aside", "base", "basefont", "blockquote", "body", "caption", "center", "col",
        "colgroup", "dd", "details", "dialog", "dir", "div", "dl", "dt", "fieldset", "figcaption", "figure",
        "footer", "form", "frame", "frameset", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header", "hr",
        "html", "iframe", "legend", "li", "link", "main", "menu", "menuitem", "nav", "noframes", "ol",
        "optgroup", "option", "p", "param", "search", "section", "source", "summary", "table", "tbody",
        "td", "tfoot", "th", "thead", "title", "tr", "track", "ul"
    ]

    private func rawHTMLTag(_ line: Substring) -> String? {
        guard line.first == "<" else { return nil }
        let isClosing = line.hasPrefix("</")
        let tag = line.dropFirst(isClosing ? 2 : 1).prefix { $0.isLetter || $0.isNumber }
        let name = tag.lowercased()
        let literal = !isClosing && ["pre", "script", "style", "textarea"].contains(name)
        guard literal || Self.blockTags.contains(name) else { return nil }
        let rest = line[tag.endIndex...]
        if let next = rest.first, next != ">", !isSpace(next), !rest.hasPrefix("/>") { return nil }
        return name
    }

    private func match(_ containers: [MarkdownContainer], in line: Substring) -> (depth: Int, body: Substring) {
        var body = line
        for (depth, container) in containers.enumerated() {
            guard let rest = container.continuation(in: body) else { return (depth, body) }
            body = rest
        }
        return (containers.count, body)
    }

    /// A block without a closing delimiter ends at the edge of its enclosing list item or quote.
    private func endOfBlock(
        from start: String.Index,
        remaining: inout Substring,
        containers: [MarkdownContainer],
        untilBlank: Bool = false,
        closes: (Substring) -> Bool
    ) -> String.Index {
        var end = start
        while !remaining.isEmpty {
            var next = remaining
            let line = takeLine(from: &next)
            let continuation = match(containers, in: line)
            if untilBlank, continuation.body.allSatisfy(isSpace) { return end }
            if continuation.depth < containers.count, !continuation.body.allSatisfy(isSpace) { return end }

            remaining = next
            end = line.endIndex
            if closes(continuation.body) { return end }
        }
        return remaining.endIndex
    }
}
