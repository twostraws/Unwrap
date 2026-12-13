//
//  GraphQLSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct GraphQLSyntaxGrammar: SyntaxGrammar {
    private static let punctuation: Set<Character> = ["!", "$", "&", "(", ")", ":", "=", "@", "[", "]", "{", "|", "}"]

    func tokens(in source: String) -> [SyntaxToken] {
        let number = /-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?(?![0-9A-Za-z_.])/
        var result = [SyntaxToken]()
        var context = GraphQLContext()
        var index = source.startIndex

        while index < source.endIndex {
            let start = index
            let character = source[index]
            source.formIndex(after: &index)
            guard !isIgnored(character) else { continue }

            let kind: SyntaxTokenKind
            if character.unicodeScalars.first == "#" {
                index = endOfComment(in: source, from: index)
                kind = .comment
            } else if character.unicodeScalars.first == "\"" {
                index = endOfString(in: source, from: start)
                kind = .string
            } else if character == ".", source[start...].hasPrefix("...") {
                source.formIndex(&index, offsetBy: 2)
                kind = .operator
            } else if isNameStart(character) {
                index = endOfName(in: source, from: index)
                kind = context.nameKind(source[start..<index], followedBy: nextCharacter(in: source, from: index))
            } else if character == "$" || character == "@", index < source.endIndex, isNameStart(source[index]) {
                index = endOfName(in: source, from: index)
                kind = character == "$" ? .variable : .directive
            } else if Self.punctuation.contains(character) {
                kind = .operator
            } else if character.isNumber || ".+-".contains(character) {
                guard let match = source[start...].prefixMatch(of: number) else {
                    // Don't retry inside an invalid number such as 01, 1e+ or 0x10.
                    while index < source.endIndex, isNameStart(source[index]) || source[index].isNumber || ".+-".contains(source[index]) {
                        source.formIndex(after: &index)
                    }
                    continue
                }
                index = match.range.upperBound
                kind = .number
            } else {
                continue
            }

            if kind != .comment {
                context.record(source[start..<index], kind: kind)
            }
            result.append(SyntaxToken(kind: kind, range: start..<index, scopes: ["source.graphql", kind.rawValue]))
        }
        return result
    }

    private func isNameStart(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character == "_")
    }

    private func endOfName(in source: String, from start: String.Index) -> String.Index {
        var index = start
        while index < source.endIndex, source[index].isASCII, isNameStart(source[index]) || source[index].isNumber {
            source.formIndex(after: &index)
        }
        return index
    }

    private func isIgnored(_ character: Character) -> Bool {
        character.isWhitespace || character == "," || character == "\u{FEFF}"
    }

    private func nextCharacter(in source: String, from start: String.Index) -> Character? {
        var index = start
        while index < source.endIndex {
            if source[index].unicodeScalars.first == "#" {
                index = endOfComment(in: source, from: index)
            } else if isIgnored(source[index]) {
                source.formIndex(after: &index)
            } else {
                return source[index]
            }
        }
        return nil
    }

    private func isLineEnding(_ character: Character) -> Bool {
        character == "\r" || character == "\n" || character == "\r\n"
    }

    private func endOfComment(in source: String, from start: String.Index) -> String.Index {
        source[start...].firstIndex(where: isLineEnding) ?? source.endIndex
    }

    private func endOfString(in source: String, from start: String.Index) -> String.Index {
        // A quote can share a grapheme with a combining mark in the string.
        let scalars = source.unicodeScalars
        let tripleQuote = "\"\"\"".unicodeScalars
        let block = scalars[start...].starts(with: tripleQuote)
        var index = scalars.index(start, offsetBy: block ? 3 : 1)
        var escaped = false

        while index < scalars.endIndex {
            let scalar = scalars[index]
            if block {
                // Only a backslash immediately before three quotes is an escape.
                if scalar == "\\", scalars[index...].starts(with: "\\\"\"\"".unicodeScalars) {
                    scalars.formIndex(&index, offsetBy: 4)
                    continue
                }
                if scalar == "\"", scalars[index...].starts(with: tripleQuote) {
                    scalars.formIndex(&index, offsetBy: 3)
                    break
                }
            } else {
                if scalar == "\r" || scalar == "\n" { break }
                if scalar == "\"", !escaped {
                    scalars.formIndex(after: &index)
                    break
                }
                escaped = !escaped && scalar == "\\"
            }
            scalars.formIndex(after: &index)
        }

        while index < source.endIndex, index.samePosition(in: source) == nil {
            scalars.formIndex(after: &index)
        }
        return index
    }
}
