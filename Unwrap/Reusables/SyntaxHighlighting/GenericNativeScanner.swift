//
//  GenericNativeScanner.swift
//  Unwrap
//

nonisolated struct GenericNativeScanner: Sendable {
    let configuration: Configuration

    static let cStyleOperators = [
        "===", "!==", ">>>=", "<<=", ">>=", "??=", "&&=", "||=", "**=",
        "?->", "=>", "->", "::", "++", "--", "==", "!=", "<=", ">=",
        "&&", "||", "??", "?.", "+=", "-=", "*=", "/=", "%=", "&=",
        "|=", "^=", "<<", ">>>", ">>", "**", "...", "..", "=", "+",
        "-", "*", "/", "%", "<", ">", "!", "&", "|", "^", "~", "?",
        ":", "."
    ]

    static let cStyleStrings = [
        StringDelimiter("\""),
        StringDelimiter("'")
    ]

    static let cStyleBlockComments = [BlockComment("/*", "*/")]

    func tokens(
        in source: String,
        customToken: ((Context) -> SyntaxToken?)? = nil,
        classifyIdentifier: ((Context, Substring, SyntaxTokenKind) -> SyntaxTokenKind)? = nil
    ) -> [SyntaxToken] {
        guard source.isEmpty == false else { return [] }

        var result = [SyntaxToken]()
        var index = source.startIndex
        var previous: SyntaxToken?
        var beforePrevious: SyntaxToken?
        var separator: Character?
        var declarationKeyword: String?
        var braceDepth = 0

        while index < source.endIndex {
            let character = source[index]

            if character.isWhitespace {
                source.formIndex(after: &index)
                continue
            }

            let context = Context(
                scanner: self, source: source, index: index,
                previous: previous, beforePrevious: beforePrevious, separator: separator, braceDepth: braceDepth,
                declarationKeyword: declarationKeyword
            )
            let count = result.count

            // Comments and whitespace between a declaration and its name are
            // transparent. Unstyled punctuation still ends declaration context.
            defer {
                if result.count == count {
                    separator = character
                    declarationKeyword = nil
                } else if let last = result.last, last.kind != .comment, last.kind != .documentationComment {
                    separator = nil
                    beforePrevious = previous
                    previous = last
                    declarationKeyword = last.kind == .keyword ? normalized(String(source[last.range])) : nil
                }
            }

            if let special = customToken?(context),
               special.range.lowerBound >= index, !special.range.isEmpty,
               special.range.upperBound <= source.endIndex {
                result.append(special)
                index = special.range.upperBound
                continue
            }

            if character == "{" {
                braceDepth += 1
                source.formIndex(after: &index)
                continue
            }

            if character == "}" {
                braceDepth = max(0, braceDepth - 1)
                source.formIndex(after: &index)
                continue
            }

            if let comment = matchingBlockComment(in: source, at: index) {
                let start = index
                index = endOfBlockComment(comment, in: source, from: index)
                let kind: SyntaxTokenKind = source[start...].hasPrefix("/**")
                    || source[start...].hasPrefix("/*!")
                    ? .documentationComment
                    : .comment
                result.append(token(kind, start..<index))
                continue
            }

            if matchingLineComment(in: source, at: index) != nil {
                let start = index

                while index < source.endIndex, !endsLineComment(source[index]) {
                    source.formIndex(after: &index)
                }

                let kind: SyntaxTokenKind = source[start...].hasPrefix("///")
                    || source[start...].hasPrefix("//!")
                    ? .documentationComment
                    : .comment
                result.append(token(kind, start..<index))
                continue
            }

            if let delimiter = matchingStringDelimiter(in: source, at: index) {
                let start = index
                index = endOfString(delimiter, in: source, from: index)
                result.append(token(.string, start..<index))
                continue
            }

            if let variablePrefix = matchingVariablePrefix(in: source, at: index) {
                let start = index
                index = endOfVariable(
                    in: source,
                    from: index,
                    prefixLength: variablePrefix.count
                )
                result.append(token(.variable, start..<index))
                continue
            }

            if character == "@", let wordEnd = endOfAtWord(in: source, from: index) {
                let value = normalized(String(source[index..<wordEnd]))
                let kind: SyntaxTokenKind = configuration.keywords.contains(value) ? .keyword : .attribute
                result.append(token(kind, index..<wordEnd))
                index = wordEnd
                continue
            }

            if (character.isASCII && character.isNumber) || isFractionBeginning(in: source, at: index) {
                // A single dot introduces a Rust tuple index (pair.0.1). A range
                // operator (0..255u8) still permits a full number on the right.
                let isTupleIndex = configuration.language == .rust && context.previousText == "."
                let end = endOfNumber(in: source, from: index, isTupleIndex: isTupleIndex)
                result.append(token(.number, index..<end))
                index = end
                continue
            }

            if isIdentifierStart(character) {
                let start = index
                index = endOfIdentifier(in: source, from: index)
                let kind = identifierKind(in: context, range: start..<index)
                let refined = classifyIdentifier?(context, source[start..<index], kind) ?? kind
                result.append(token(refined, start..<index))
                continue
            }

            if let operatorValue = matchingOperator(in: source, at: index) {
                let end = advanced(index, by: operatorValue.count, in: source)
                result.append(token(.operator, index..<end))
                index = end
                continue
            }

            if Self.operatorCharacters.contains(character) {
                let end = source.index(after: index)
                result.append(token(.operator, index..<end))
                index = end
                continue
            }

            source.formIndex(after: &index)
        }

        return result
    }

    func token(_ kind: SyntaxTokenKind, _ range: Range<String.Index>) -> SyntaxToken {
        SyntaxToken(
            kind: kind,
            range: range,
            scopes: ["source.\(configuration.language.rawValue)", kind.rawValue]
        )
    }

    func normalized(_ value: String) -> String {
        configuration.isCaseInsensitive ? value.lowercased() : value
    }

    private func matchingLineComment(in source: String, at index: String.Index) -> String? {
        configuration.lineCommentMarkers.first { source[index...].hasPrefix($0) }
    }

    private func matchingBlockComment(
        in source: String,
        at index: String.Index
    ) -> BlockComment? {
        configuration.blockComments.first { source[index...].hasPrefix($0.opening) }
    }

    private func matchingStringDelimiter(
        in source: String,
        at index: String.Index
    ) -> StringDelimiter? {
        configuration.stringDelimiters.first { source[index...].hasPrefix($0.opening) }
    }

    private func matchingVariablePrefix(in source: String, at index: String.Index) -> String? {
        configuration.variablePrefixes.first { source[index...].hasPrefix($0) }
    }

    private func matchingOperator(in source: String, at index: String.Index) -> String? {
        configuration.operators.first { source[index...].hasPrefix($0) }
    }

    func endOfBlockComment(
        _ comment: BlockComment,
        in source: String,
        from start: String.Index
    ) -> String.Index {
        var index = advanced(start, by: comment.opening.count, in: source)
        var depth = 1

        while index < source.endIndex {
            if comment.allowsNesting, source[index...].hasPrefix(comment.opening) {
                depth += 1
                index = advanced(index, by: comment.opening.count, in: source)
            } else if source[index...].hasPrefix(comment.closing) {
                depth -= 1
                index = advanced(index, by: comment.closing.count, in: source)

                if depth == 0 {
                    return index
                }
            } else {
                source.formIndex(after: &index)
            }
        }

        return source.endIndex
    }

    func endOfString(
        _ delimiter: StringDelimiter,
        in source: String,
        from start: String.Index
    ) -> String.Index {
        var index = advanced(start, by: delimiter.opening.count, in: source)

        while index < source.endIndex {
            if let escapeCharacter = delimiter.escapeCharacter,
               source[index] == escapeCharacter {
                source.formIndex(after: &index)

                if index < source.endIndex {
                    source.formIndex(after: &index)
                }

                continue
            }

            if source[index...].hasPrefix(delimiter.closing) {
                let closingEnd = advanced(index, by: delimiter.closing.count, in: source)

                if delimiter.doublesClosingDelimiter,
                   closingEnd < source.endIndex,
                   source[closingEnd...].hasPrefix(delimiter.closing) {
                    index = advanced(closingEnd, by: delimiter.closing.count, in: source)
                    continue
                }

                return closingEnd
            }

            if !delimiter.allowsNewlines, endsSingleLineString(source[index]) {
                return index
            }

            source.formIndex(after: &index)
        }

        return source.endIndex
    }

    func nextNonWhitespaceIndex(
        in source: String,
        after start: String.Index
    ) -> String.Index? {
        var index = start

        while index < source.endIndex, source[index].isWhitespace {
            source.formIndex(after: &index)
        }

        return index < source.endIndex ? index : nil
    }

    func advanced(
        _ index: String.Index,
        by distance: Int,
        in source: String
    ) -> String.Index {
        source.index(index, offsetBy: distance, limitedBy: source.endIndex) ?? source.endIndex
    }

    private static let operatorCharacters: Set<Character> = [
        "=", "+", "-", "*", "/", "%", "<", ">", "!", "&", "|", "^", "~", "?", ":", "."
    ]
}
