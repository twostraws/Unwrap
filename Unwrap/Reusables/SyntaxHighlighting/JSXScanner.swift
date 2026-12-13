//
//  JSXScanner.swift
//  Unwrap
//

/// JSX and TSX switch back to JavaScript inside braces. An expression can itself
/// contain elements, so retain the enclosing tag or text until the matching brace.
nonisolated struct JSXScanner {
    typealias Context = GenericNativeScanner.Context

    var javascript = JavaScriptLexing()
    private var regions = [JSXRegion]()
    private var tagAfterComment: SyntaxToken?

    var isReadingTag: Bool { regions.last == .openingTag }

    mutating func token(
        _ context: Context,
        isGeneric: (Context) -> Bool = { _ in false }
    ) -> SyntaxToken? {
        let source = context.source
        let index = context.index
        let character = source[index]

        if character == "/", isReadingTag || regions.last == .closingTag || tagAfterComment != nil,
           source[index...].hasPrefix("/*") || source[index...].hasPrefix("//") {
            return javascript.specialToken(context)
        }

        if let tagAfterComment {
            // A closing slash may separate comments before the tag name.
            if index < tagAfterComment.range.lowerBound {
                return context.token(.plain, to: source.index(after: index))
            }
            self.tagAfterComment = nil
            return tagAfterComment
        }

        switch regions.last {
        case .openingTag, .children:
            if character == "{" {
                regions.append(.expression(braceDepth: context.braceDepth + 1))
            } else if character == "<", let tag = element(context) {
                return tag
            } else if isReadingTag {
                return attributeOrEnd(context)
            } else {
                return text(context)
            }
        case .closingTag:
            regions.removeLast()
            if character == ">" {
                return context.token(.plain, to: source.index(after: index))
            }
        case .expression, nil:
            if character == "}", javascript.substitutionBraces.last != context.braceDepth,
               regions.last == .expression(braceDepth: context.braceDepth) {
                regions.removeLast()
            } else if character == "<", javascript.expectsOperand(context), !isGeneric(context),
                      let tag = element(context) {
                return tag
            }
        }

        return javascript.specialToken(context)
    }

    private mutating func element(_ context: Context) -> SyntaxToken? {
        let source = context.source
        let next = source.index(after: context.index)
        let first = context.nextCodeIndex(after: next)
        let isClosing = source[first...].first == "/"
        let afterSlash = isClosing ? source.index(after: first) : first
        let start = isClosing ? context.nextCodeIndex(after: afterSlash) : first

        guard start < source.endIndex else { return nil }
        let isFragment = source[start] == ">"
        let end = isFragment ? source.index(after: start) : nameEnd(in: source, from: start, allowMember: true)
        guard let end else { return nil }

        // A partial "</" shouldn't end the current element while the user types.
        if isClosing, regions.last == .children {
            regions.removeLast()
        }

        if isFragment {
            if !isClosing {
                regions.append(.children)
            }
        } else {
            regions.append(isClosing ? .closingTag : .openingTag)
        }

        // Leave any comments between the delimiters for the JavaScript scanner.
        if source[next..<first].contains("/") || source[afterSlash..<start].contains("/") {
            tagAfterComment = context.scanner.token(.tag, start..<end)
            return context.token(isFragment ? .tag : .plain, to: next)
        }
        return context.scanner.token(.tag, (isFragment ? context.index : start)..<end)
    }

    private mutating func attributeOrEnd(_ context: Context) -> SyntaxToken? {
        let source = context.source
        let index = context.index
        let next = source.index(after: index)

        switch source[index] {
        case ">":
            regions[regions.count - 1] = .children
            return context.token(.plain, to: next)
        case "/":
            let close = context.nextCodeIndex(after: next)
            guard source[close...].first == ">" else { return nil }
            if source[next..<close].contains("/") {
                regions[regions.count - 1] = .closingTag
                return context.token(.plain, to: next)
            }
            regions.removeLast()
            return context.token(.plain, to: source.index(after: close))
        case "'", "\"":
            // Backslashes are literal in JSX attributes and newlines are allowed.
            let quote = source[next...].firstIndex(of: source[index])
            return context.token(.string, to: quote.map { source.index(after: $0) } ?? source.endIndex)
        default:
            guard let end = nameEnd(in: source, from: index, allowMember: false) else { return nil }
            return context.token(.attribute, to: end)
        }
    }

    private func nameEnd(in source: String, from start: String.Index, allowMember: Bool) -> String.Index? {
        guard source[start].isLetter || source[start] == "_" || source[start] == "$" else { return nil }
        var index = source.index(after: start)
        while index < source.endIndex {
            let character = source[index]
            guard character.isLetter || character.isNumber || "_$-:".contains(character)
                || allowMember && character == "." else { break }
            source.formIndex(after: &index)
        }
        return index
    }

    private func text(_ context: Context) -> SyntaxToken {
        let source = context.source
        var end = source.index(after: context.index)
        var cursor = end
        while cursor < source.endIndex, source[cursor] != "{", source[cursor] != "<" {
            let isSpace = source[cursor].isWhitespace
            source.formIndex(after: &cursor)
            if !isSpace {
                end = cursor
            }
        }
        return context.token(.plain, to: end)
    }
}
