//
//  ScalarDelimiterGrammar.swift
//  Unwrap
//

/// A quote or closing brace is one source scalar, even when the next scalar
/// combines with it to form a single Swift Character. Give the scanner a
/// separate boundary and map its ranges back to the untouched source.
nonisolated struct ScalarDelimiterGrammar: SyntaxGrammar {
    private let grammar: any SyntaxGrammar
    private let separatesNameMarks: Bool

    init(_ grammar: any SyntaxGrammar, separatesNameMarks: Bool = false) {
        self.grammar = grammar
        self.separatesNameMarks = separatesNameMarks
    }

    func tokens(in source: String) -> [SyntaxToken] {
        guard let spelling = lexicalSpelling(of: source) else { return grammar.tokens(in: source) }

        // Both strings have the same number of scalars. Advance in tandem so
        // even a file with many substitutions only needs one pass over them.
        var scanned = spelling.unicodeScalars.startIndex
        var original = source.unicodeScalars.startIndex
        func originalIndex(_ end: String.Index) -> String.Index {
            while scanned < end {
                spelling.unicodeScalars.formIndex(after: &scanned)
                source.unicodeScalars.formIndex(after: &original)
            }
            return original
        }

        return grammar.tokens(in: spelling).map { token in
            let start = originalIndex(token.range.lowerBound)
            var end = originalIndex(token.range.upperBound)
            // Only tag delimiters need a separate boundary. Keep a comparison
            // operator and its attached marks together in the rendered span.
            if token.kind == .operator, let last = spelling[token.range].last,
               last == "<" || last == ">", end.samePosition(in: source) == nil {
                end = source.index(after: source.unicodeScalars.index(before: end))
            }
            return SyntaxToken(kind: token.kind, range: start..<end, scopes: token.scopes)
        }
    }

    private func lexicalSpelling(of source: String) -> String? {
        guard source.utf8.contains(where: { $0 >= 128 }) else { return nil }
        // Only split angles in grammars with tags. In Swift a combining
        // mark can legitimately be part of an operator.
        let usesTags = grammar is MarkupSyntaxGrammar || grammar is JSXSyntaxGrammar
            || grammar is TSXSyntaxGrammar || grammar is PHPSyntaxGrammar
        let delimiters = ("\"'`\\(){}[]/:#$*-" + (usesTags ? "<>" : "")).unicodeScalars
        let requiresSeparator = grammar is MarkdownSyntaxGrammar || grammar is YAMLSyntaxGrammar
        var result = ""
        var start = source.startIndex
        var inName = false
        for index in source.indices {
            let character = source[index]
            // Some shorthand $names permit letters and digits but no combining marks.
            if separatesNameMarks {
                inName = character == "$" || inName && (character.isLetter || character.isNumber || character == "_")
            }
            guard !character.isASCII else { continue }
            let scalars = character.unicodeScalars
            guard scalars.count > 1 else { continue }

            // Some Unicode scalars attach to the following punctuation. Others
            // attach to the preceding delimiter, including emoji modifiers.
            let boundary: String.UnicodeScalarView.Index
            if let delimiter = scalars.firstIndex(where: delimiters.contains) {
                if grammar is SwiftSyntaxGrammar, delimiter == scalars.startIndex,
                   keepsOperatorMark(on: scalars[delimiter], after: source[..<index]) {
                    continue
                }
                boundary = delimiter
            } else if inName, let mark = scalars.dropFirst().first,
                      mark.properties.isGraphemeExtend || mark == "\u{200D}" || mark.properties.generalCategory == .spacingMark {
                boundary = scalars.startIndex
            } else {
                continue
            }

            // A space would turn a keycap into a Markdown block marker or
            // make a YAML colon end a key. Use a private-use scalar
            // that is neither syntax nor whitespace in those grammars.
            let replacement: Unicode.Scalar = requiresSeparator ? "\u{E000}" : " "
            result += source[start..<index]
            for scalarIndex in scalars.indices {
                result.unicodeScalars.append(scalarIndex == boundary ? scalars[scalarIndex] : replacement)
            }
            start = source.index(after: index)
        }
        guard start != source.startIndex else { return nil }
        result += source[start...]
        return result
    }

    /// Swift permits combining marks in custom operators. Only split one
    /// from a slash or star when it touches a comment or raw regex delimiter.
    private func keepsOperatorMark(on scalar: Unicode.Scalar, after prefix: Substring) -> Bool {
        switch scalar {
        case "-": true
        case "*": !prefix.hasSuffix("/") && !prefix.hasSuffix("/*")
        case "/": prefix.last != "/" && prefix.last != "*" && prefix.last != "#"
        default: false
        }
    }
}
