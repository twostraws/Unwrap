//
//  CSSSyntaxGrammar+Lexemes.swift
//  Unwrap
//

extension CSSSyntaxGrammar {
    static func lexeme(_ context: GenericNativeScanner.Context) -> SyntaxToken? {
        let source = context.source
        let index = context.index
        let character = source[index]
        let next = source.index(after: index)

        if context.previousText == "(", context.beforePreviousText.lowercased() == "url",
           context.beforePrevious?.range.upperBound == context.previous?.range.lowerBound,
           character != "\"", character != "'", character != ")" {
            return context.token(.string, to: endOfName(in: source, from: index, isURL: true))
        }

        // Keep these until the classification pass, then leave them unstyled.
        if "{};()[],".contains(character) {
            return context.token(.plain, to: next)
        }
        if character == "U" || character == "u", next < source.endIndex, source[next] == "+",
           let end = endOfUnicodeRange(in: context, from: source.index(after: next)) {
            return context.token(.number, to: end)
        }
        if character == "+" || character == "-", next < source.endIndex {
            let digits = source[next] == "." ? source.index(after: next) : next
            if digits < source.endIndex, source[digits].isNumber {
                return context.token(.number, to: context.endOfNumber(from: next))
            }
        }

        let prefixed = character == "#" || character == "." || character == "@"
        let name = prefixed ? next : index
        guard name < source.endIndex, character == "#" || !source[name].isNumber else { return nil }
        let end = endOfName(in: source, from: name)
        guard end > name, character != "-" || end > next else { return nil }
        if character == "@" { return context.token(.directive, to: end) }
        return context.token(prefixed ? .selector : .identifier, to: end)
    }

    private static func endOfUnicodeRange(in context: GenericNativeScanner.Context, from start: String.Index) -> String.Index? {
        let source = context.source
        let startsRange = context.previousText == ":" && context.beforePreviousText.lowercased() == "unicode-range"
        let continuesRange = context.previousText == "," && context.beforePreviousText.lowercased().hasPrefix("u+")
        guard startsRange || continuesRange else { return nil }

        let field = source[start...].prefix(6)
        let hex = field.prefix(while: \.isHexDigit)
        let wildcards = field[hex.endIndex...].prefix { $0 == "?" }
        if !wildcards.isEmpty { return wildcards.endIndex }
        guard !hex.isEmpty else { return nil }
        let end = hex.endIndex
        guard end < source.endIndex, source[end] == "-" else { return end }
        let upper = source[source.index(after: end)...].prefix(6).prefix(while: \.isHexDigit)
        return upper.isEmpty ? end : upper.endIndex
    }

    // An escaped punctuation mark or a hexadecimal escape plus its optional
    // separating space is part of the same name, e.g. ".sm\:block" or "#\31 23".
    private static func endOfName(in source: String, from start: String.Index, isURL: Bool = false) -> String.Index {
        var index = start
        while index < source.endIndex {
            let character = source[index]
            if character == "\\" {
                let escape = source.index(after: index)
                guard escape < source.endIndex, !source[escape].isNewline else { break }
                index = escape
                if source[index].isHexDigit {
                    for _ in 0..<6 {
                        guard index < source.endIndex, source[index].isHexDigit else { break }
                        source.formIndex(after: &index)
                    }
                    if index < source.endIndex, source[index].isWhitespace {
                        source.formIndex(after: &index)
                    }
                } else {
                    source.formIndex(after: &index)
                }
                continue
            }
            if character.isWhitespace { break }
            if isURL {
                if character == ")" { break }
            } else if character.isASCII && !character.isLetter && !character.isNumber && character != "-" && character != "_" {
                break
            }
            source.formIndex(after: &index)
        }
        return index
    }
}
