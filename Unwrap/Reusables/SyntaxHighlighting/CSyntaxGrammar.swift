//
//  CSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct CSyntaxGrammar: SyntaxGrammar {
    static let keywords: Set<String> = [
        "_Alignas", "_Alignof", "_Atomic", "_Bool", "_Complex", "_Generic", "_Imaginary",
        "_Noreturn", "_Static_assert", "_Thread_local", "auto", "break", "case", "char", "const",
        "continue", "default", "do", "double", "else", "enum", "extern", "float", "for", "goto",
        "if", "inline", "int", "long", "register", "restrict", "return", "short", "signed", "sizeof",
        "static", "struct", "switch", "typedef", "union", "unsigned", "void", "volatile", "while"
    ]

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .c,
            keywords: keywords.union([
                "_BitInt", "_Decimal32", "_Decimal64", "_Decimal128", "alignas", "alignof", "bool",
                "constexpr", "nullptr", "static_assert", "thread_local", "typeof", "typeof_unqual"
            ]),
            builtins: CFamilySyntax.builtins.union(["nullptr_t"]),
            typeDeclarationKeywords: ["struct", "enum", "union"],
            blockComments: GenericNativeScanner.cStyleBlockComments,
            stringDelimiters: CFamilySyntax.stringDelimiters,
            operators: CFamilySyntax.operators + ["::"]
        )
    )

    func tokens(in source: String) -> [SyntaxToken] {
        var attributes = CFamilyAttributes()
        var aliases = CFamilyTypedefs()
        var preprocessor = CFamilyPreprocessor()

        return Self.scanner.tokens(in: source, customToken: { context in
            attributes.observe(context)
            aliases.observe(context)
            return preprocessor.specialToken(context)
        }, classifyIdentifier: { context, word, kind in
            if attributes.isAttribute { return .attribute }
            if let macro = preprocessor.kind(context, word) { return macro }

            let next = CFamilySyntax.nextSignificantCharacter(in: source, after: word.endIndex)
            if context.previousText == "." || context.previousText == "->" {
                return next == "(" ? .function : .property
            }
            let adjusted = kind == .identifier && next == "(" ? SyntaxTokenKind.function : kind
            return aliases.classify(context, word, adjusted)
        })
    }
}
