//
//  GenericNativeScanner+Context.swift
//  Unwrap
//

extension GenericNativeScanner {
    /// A snapshot at the current character. Grammars can consume an exceptional
    /// literal or refine a name without reimplementing the scanner's main loop.
    nonisolated struct Context {
        let scanner: GenericNativeScanner
        let source: String
        let index: String.Index
        let previous: SyntaxToken?
        let beforePrevious: SyntaxToken?
        /// The last unstyled punctuation since the previous token, ignoring comments.
        let separator: Character?
        let braceDepth: Int
        let declarationKeyword: String?

        var language: SyntaxLanguage { scanner.configuration.language }
        var previousText: Substring { previous.map { source[$0.range] } ?? "" }
        var beforePreviousText: Substring { beforePrevious.map { source[$0.range] } ?? "" }

        func token(_ kind: SyntaxTokenKind, to end: String.Index) -> SyntaxToken {
            scanner.token(kind, index..<end)
        }

        func nextNonWhitespace(after start: String.Index) -> Character? {
            scanner.nextNonWhitespaceIndex(in: source, after: start).map { source[$0] }
        }

        /// For grammars with // line comments and non-nesting /* block comments */.
        func nextCodeIndex(after start: String.Index) -> String.Index {
            var cursor = start
            while let index = scanner.nextNonWhitespaceIndex(in: source, after: cursor) {
                if source[index...].hasPrefix("/*") {
                    cursor = scanner.endOfBlockComment(.init("/*", "*/"), in: source, from: index)
                } else if source[index...].hasPrefix("//") {
                    cursor = source[index...].firstIndex(where: scanner.endsLineComment) ?? source.endIndex
                } else {
                    return index
                }
            }
            return source.endIndex
        }

        func endOfWord(from start: String.Index) -> String.Index {
            scanner.endOfIdentifier(in: source, from: start)
        }

        func endOfNumber(from start: String.Index) -> String.Index {
            scanner.endOfNumber(in: source, from: start)
        }

        func endOfString(_ delimiter: StringDelimiter) -> String.Index {
            scanner.endOfString(delimiter, in: source, from: index)
        }

        func endOfBlockComment(_ comment: BlockComment) -> String.Index {
            scanner.endOfBlockComment(comment, in: source, from: index)
        }
    }
}
