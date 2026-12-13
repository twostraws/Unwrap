//
//  JSONSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct JSONSyntaxGrammar: SyntaxGrammar {
    private static let punctuation: Set<Character> = ["{", "}", "[", "]", ":", ","]

    func tokens(in source: String) -> [SyntaxToken] {
        let number = /-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?/
        var tokens = [SyntaxToken]()
        var index = source.startIndex

        while index < source.endIndex {
            let start = index
            let character = source[index]
            source.formIndex(after: &index)
            guard !character.isWhitespace else { continue }

            let kind: SyntaxTokenKind
            if Self.punctuation.contains(character) {
                kind = .operator
            } else if character.unicodeScalars.first == "\"" {
                kind = scanString(in: source, index: &index)
            } else {
                // Match the entire value so unfinished numbers and invalid suffixes stay uncolored.
                while index < source.endIndex,
                      !source[index].isWhitespace,
                      !Self.punctuation.contains(source[index]),
                      source[index].unicodeScalars.first != "\"" {
                    source.formIndex(after: &index)
                }

                let value = source[start..<index]
                switch value {
                case "true", "false":
                    kind = .boolean
                case "null":
                    kind = .keyword
                default:
                    guard value.wholeMatch(of: number) != nil else { continue }
                    kind = .number
                }
            }

            tokens.append(SyntaxToken(kind: kind, range: start..<index, scopes: ["source.json", kind.rawValue]))
        }

        return tokens
    }

    private func scanString(in source: String, index: inout String.Index) -> SyntaxTokenKind {
        var escaped = false

        while index < source.endIndex {
            let character = source[index]
            // Other Unicode line separators are legal inside a JSON string.
            if character == "\n" || character == "\r" || character == "\r\n" { break }
            source.formIndex(after: &index)

            // A quote can share a grapheme with a combining mark inside the string.
            let scalar = character.unicodeScalars.last
            if scalar == "\"", !escaped {
                let next = source[index...].first { !$0.isWhitespace }
                return next == ":" ? .property : .string
            }

            escaped = !escaped && scalar == "\\"
        }

        return .string
    }
}
