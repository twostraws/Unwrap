//
//  GenericNativeScanner+Identifiers.swift
//  Unwrap
//

nonisolated extension GenericNativeScanner {
    func endOfVariable(
        in source: String,
        from start: String.Index,
        prefixLength: Int
    ) -> String.Index {
        var index = advanced(start, by: prefixLength, in: source)
        guard index < source.endIndex else { return index }

        if source[index] == "{" {
            source.formIndex(after: &index)
            var depth = 1

            while index < source.endIndex, depth > 0 {
                if source[index] == "{" {
                    depth += 1
                } else if source[index] == "}" {
                    depth -= 1
                }

                source.formIndex(after: &index)
            }

            return index
        }

        if Self.specialVariableCharacters.contains(source[index]) {
            return source.index(after: index)
        }

        while index < source.endIndex, isIdentifierBody(source[index]) {
            source.formIndex(after: &index)
        }

        return index
    }

    func endOfAtWord(in source: String, from start: String.Index) -> String.Index? {
        var index = source.index(after: start)
        guard index < source.endIndex, isIdentifierStart(source[index]) else { return nil }
        index = endOfIdentifier(in: source, from: index)
        return index
    }

    func endOfIdentifier(in source: String, from start: String.Index) -> String.Index {
        var index = start

        while index < source.endIndex, isIdentifierBody(source[index]) {
            source.formIndex(after: &index)
        }

        return index
    }

    func identifierKind(in context: Context, range: Range<String.Index>) -> SyntaxTokenKind {
        let source = context.source
        let previousWord = context.declarationKeyword
        let sourceWord = String(source[range])
        let word = normalized(sourceWord)

        if configuration.keywords.contains(word) {
            return .keyword
        }

        if configuration.builtins.contains(word) {
            return .builtin
        }

        if configuration.booleans.contains(word) {
            return .boolean
        }

        if let previousWord,
           configuration.typeDeclarationKeywords.contains(previousWord) {
            return .className
        }

        let nextCharacter = nextNonWhitespaceIndex(in: source, after: range.upperBound)
            .map { source[$0] }
        let isDeclaredFunction = previousWord.map {
            configuration.functionDeclarationKeywords.contains($0)
        } ?? false
        let isCall = nextCharacter == "("
            || configuration.classifiesCallsBeforeBracesAsFunctions && nextCharacter == "{"

        if isDeclaredFunction || isCall {
            return .function
        }

        if configuration.classNames.contains(word)
            || configuration.classifiesCapitalizedIdentifiersAsClasses
                && sourceWord.first?.isUppercase == true {
            return .className
        }

        // A full stop in a comment, number or range isn't a member operator.
        if context.separator == nil, context.previous?.kind == .operator,
           context.previousText == "." || context.previousText == "?." {
            return .property
        }

        return .identifier
    }

    func isIdentifierStart(_ character: Character) -> Bool {
        if configuration.language == .python, !character.isASCII {
            guard let first = character.unicodeScalars.first, first.properties.isXIDStart || first == "_" else { return false }
            return character.unicodeScalars.dropFirst().allSatisfy { $0.properties.isXIDContinue }
        }
        return character.isLetter
            || character == "_"
            || configuration.additionalIdentifierStartCharacters.contains(character)
    }

    private func isIdentifierBody(_ character: Character) -> Bool {
        if configuration.language == .python, !character.isASCII {
            return character.unicodeScalars.allSatisfy { $0.properties.isXIDContinue }
        }
        return isIdentifierStart(character)
            || character.isNumber
            || configuration.additionalIdentifierBodyCharacters.contains(character)
    }

    private static let specialVariableCharacters: Set<Character> = [
        "@", "*", "#", "?", "-", "$", "!"
    ]
}
