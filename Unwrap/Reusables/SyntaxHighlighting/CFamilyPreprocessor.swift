//
//  CFamilyPreprocessor.swift
//  Unwrap
//

nonisolated struct CFamilyPreprocessor {
    private typealias Context = GenericNativeScanner.Context
    private var directive: Substring = ""
    private var conditionEnd: String.Index?

    mutating func specialToken(_ context: GenericNativeScanner.Context) -> SyntaxToken? {
        let source = context.source
        let start = context.index
        switch source[start] {
        case "#":
            return hash(context)
        case "/" where source[start...].hasPrefix("//"):
            let documentation = source[start...].hasPrefix("///") || source[start...].hasPrefix("//!")
            let end = CFamilySyntax.lineEnd(in: source, from: start)
            return context.token(documentation ? .documentationComment : .comment, to: end)
        case "<" where expectsHeader(context):
            return CFamilySyntax.header(context)
        default:
            return nil
        }
    }

    func kind(_ context: GenericNativeScanner.Context, _ word: Substring) -> SyntaxTokenKind? {
        if word == "defined", let conditionEnd, context.index < conditionEnd { return .keyword }

        // Function-like macro definitions require an immediately adjacent opening parenthesis.
        if directive == "define", context.previous?.kind == .directive, !startsLine(context) {
            return context.source[word.endIndex...].first == "(" ? .function : .identifier
        }
        return nil
    }

    private mutating func hash(_ context: Context) -> SyntaxToken {
        let source = context.source
        let start = context.index
        if source[start...].hasPrefix("##") {
            return context.token(.operator, to: source.index(start, offsetBy: 2))
        }

        let next = source.index(after: start)
        guard startsLine(context) else { return context.token(.operator, to: next) }
        let word = skippingSpaces(source[next...]).startIndex
        guard word < source.endIndex, source[word].isLetter || source[word] == "_" else {
            directive = ""
            return context.token(.directive, to: next)
        }

        let end = context.endOfWord(from: word)
        directive = source[word..<end]
        if directive == "if" || directive == "elif" {
            conditionEnd = CFamilySyntax.lineEnd(in: source, from: end)
        }
        return context.token(.directive, to: end)
    }

    private func expectsHeader(_ context: Context) -> Bool {
        if context.previous?.kind == .directive {
            return ["include", "include_next", "import", "embed"].contains(directive) && !startsLine(context)
        }
        return ["__has_include", "__has_include_next", "__has_embed"].contains(context.previousText) && !startsLine(context)
    }

    // A continued macro can contain a stringizing # at the start of a physical line.
    // Block comments count as one space even when they span multiple lines.
    private func startsLine(_ context: Context) -> Bool {
        guard let previous = context.previous else { return true }
        var gap = context.source[previous.range.upperBound..<context.index]
        while !gap.isEmpty {
            gap = skippingSpaces(gap)
            if gap.first?.isNewline == true || gap.hasPrefix("//") { return true }
            if gap.hasPrefix("/*"), let close = gap.dropFirst(2).firstRange(of: "*/") {
                gap = gap[close.upperBound...]
            } else {
                gap = gap.dropFirst()
            }
        }
        return false
    }

    private func skippingSpaces(_ text: Substring) -> Substring {
        var rest = text
        while let character = rest.first {
            if character.isWhitespace && !character.isNewline {
                rest = rest.dropFirst()
            } else if character == "\\", rest.dropFirst().first?.isNewline == true {
                rest = rest.dropFirst(2)
            } else {
                break
            }
        }
        return rest
    }
}
