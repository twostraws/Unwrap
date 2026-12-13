//
//  JavaScriptLexing+Identifiers.swift
//  Unwrap
//

nonisolated extension JavaScriptLexing {
    /// Consume private names and names containing Unicode escapes. Leave
    /// ordinary identifiers to the scanner and keep the original spelling.
    mutating func identifier(_ context: Context, from start: String.Index) -> SyntaxToken? {
        let source = context.source
        guard start < source.endIndex,
              source[start] == "\\" || context.scanner.isIdentifierStart(source[start]) else { return nil }

        let prefixEnd = context.endOfWord(from: start)
        var end = prefixEnd
        while let escaped = Self.escapeEnd(in: source, from: end, initial: end == start) {
            end = context.endOfWord(from: escaped)
        }

        guard end > start else { return nil }
        if start != context.index {
            return context.token(context.nextNonWhitespace(after: end) == "(" ? .function : .property, to: end)
        }

        guard end != prefixEnd else {
            let name = source[start..<end]
            // Object keys and interface methods can use the same spelling as
            // clauses. Handle only the immediate body of a switch here.
            if inSwitchBody, name == "case" || name == "default",
               context.previousText != ".", context.previousText != "?." {
                return context.token(.keyword, to: end)
            }
            if name == "class" || name == "function" {
                beginDefinition(context, after: end)
            }
            if !substitutionBraces.isEmpty, name == "await" || name == "yield",
               Self.startsDivision(context, after: end) {
                return context.token(.identifier, to: end)
            }
            return nil
        }
        let fallback = context.scanner.identifierKind(in: context, range: start..<end)
        let word = source[start..<end]
        if context.language == .typescript || context.language == .tsx {
            return context.token(TypeScriptSyntaxGrammar.kind(context, word, fallback, inMemberList: inMemberList), to: end)
        }
        return context.token(Self.kind(context, word, fallback), to: end)
    }

    /// In scripts, await and yield can also be names. A regex followed by a
    /// bare operand on the same line would be invalid, so the slashes divide.
    /// Guessing a regex here could consume the next template substitution.
    private static func startsDivision(_ context: Context, after name: String.Index) -> Bool {
        let source = context.source
        let slash = context.nextCodeIndex(after: name)
        guard source[slash...].first == "/" else { return false }
        let end = regexEnd(in: source, from: slash)
        let tail = source[end...].drop { $0.isWhitespace && !$0.isECMAScriptLineTerminator }
        guard let first = tail.first, context.scanner.isIdentifierStart(first) else { return false }
        let wordEnd = context.endOfWord(from: tail.startIndex)
        return !["in", "instanceof", "as", "satisfies"].contains(tail[..<wordEnd])
    }

    // ECMA-262 IdentifierStart and IdentifierPart require the escaped code
    // point itself to be a valid identifier character at this position.
    private static func escapeEnd(in source: String, from start: String.Index, initial: Bool) -> String.Index? {
        guard source[start...].hasPrefix("\\u") else { return nil }
        var index = source.index(start, offsetBy: 2)
        let braced = source[index...].first == "{"
        if braced { source.formIndex(after: &index) }

        let digits = index
        var count = 0
        while index < source.endIndex, braced || count < 4, source[index].isASCII, source[index].isHexDigit {
            source.formIndex(after: &index)
            count += 1
        }

        guard braced ? source[index...].first == "}" : count == 4,
              let value = UInt32(source[digits..<index], radix: 16),
              let scalar = Unicode.Scalar(value) else { return nil }
        let valid = initial ? scalar.properties.isIDStart : scalar.properties.isIDContinue
        guard valid || scalar == "$" || scalar == "_" else { return nil }
        return braced ? source.index(after: index) : index
    }
}
