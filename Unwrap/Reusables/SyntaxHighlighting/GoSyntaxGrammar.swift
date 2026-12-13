//
//  GoSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct GoSyntaxGrammar: SyntaxGrammar {
    static let builtinTypes: Set<String> = [
        "any", "bool", "byte", "comparable", "complex128", "complex64", "error", "float32", "float64",
        "int", "int16", "int32", "int64", "int8", "rune", "string", "uint", "uint16", "uint32", "uint64",
        "uint8", "uintptr"
    ]

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .go,
            keywords: [
                "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough",
                "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range",
                "return", "select", "struct", "switch", "type", "var"
            ],
            builtins: builtinTypes.union([
                "append", "cap", "clear", "close", "complex", "copy", "delete", "imag", "iota", "len",
                "make", "max", "min", "new", "nil", "panic", "print", "println", "real", "recover"
            ]),
            typeDeclarationKeywords: ["type"],
            functionDeclarationKeywords: ["func"],
            lineCommentMarkers: ["//"],
            blockComments: GenericNativeScanner.cStyleBlockComments,
            stringDelimiters: [.init("`", escapeCharacter: nil, allowsNewlines: true)],
            operators: [
                "<<=", ">>=", "&^=", "...", ":=", "<-", "&^", "<<", ">>", "&&", "||", "++", "--",
                "==", "!=", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^="
            ],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func tokens(in source: String) -> [SyntaxToken] {
        let tokens = Self.scanner.tokens(in: source, customToken: Self.specialToken)
        var names = GoIdentifierContext(source: source, tokens: tokens)
        return tokens.compactMap { token in
            guard let kind = names.kind(for: token) else { return nil }
            return kind == token.kind ? token : Self.scanner.token(kind, token.range)
        }
    }

    private static func specialToken(_ context: GenericNativeScanner.Context) -> SyntaxToken? {
        let input = context.source[context.index...]
        let first = input[context.index]
        switch first {
        case "(", ")", "[", "]", "{", "}", ";", ",":
            // Keep punctuation until we can distinguish receivers, fields and generic calls.
            return context.token(.plain, to: input.index(after: context.index))
        case "/":
            if input.hasPrefix("//go:") || input.hasPrefix("// +build ") || input.hasPrefix("//line ") {
                return context.token(.directive, to: input.firstIndex(where: \.isNewline) ?? input.endIndex)
            }
        case "\"", "'":
            // Unlike raw strings, interpreted strings and runes must end on this line.
            // A trailing backslash cannot escape a newline in Go.
            var escaped = false
            for index in input.dropFirst().indices {
                let character = input[index]
                if character.isNewline { return context.token(.string, to: index) }
                if !escaped, character == first {
                    return context.token(.string, to: input.index(after: index))
                }
                escaped = !escaped && character == "\\"
            }
            return context.token(.string, to: input.endIndex)
        default:
            break
        }
        return nil
    }
}
