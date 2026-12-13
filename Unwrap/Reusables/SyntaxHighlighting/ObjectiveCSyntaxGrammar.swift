//
//  ObjectiveCSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct ObjectiveCSyntaxGrammar: SyntaxGrammar {
    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .objectiveC,
            keywords: CSyntaxGrammar.keywords.union([
                "@autoreleasepool", "@available", "@catch", "@class", "@compatibility_alias", "@defs",
                "@dynamic", "@encode", "@end", "@finally", "@implementation", "@import", "@interface",
                "@optional", "@package", "@private", "@property", "@protected", "@protocol", "@public",
                "@required", "@selector", "@synchronized", "@synthesize", "@throw", "@try",
                "__autoreleasing", "__block", "__bridge", "__bridge_retained", "__bridge_transfer",
                "__contravariant", "__covariant", "__kindof", "__nonnull", "__nullable", "__strong",
                "__typeof", "__typeof__", "__unsafe_unretained", "__weak", "_Nonnull", "_Null_unspecified",
                "_Nullable", "_Nullable_result", "instancetype", "self", "super", "typeof"
            ]),
            builtins: CFamilySyntax.builtins.union([
                "BOOL", "Class", "IMP", "Nil", "SEL", "_cmd", "id", "nil",
                "NS_CLOSED_ENUM", "NS_ENUM", "NS_ERROR_ENUM", "NS_OPTIONS"
            ]),
            booleans: ["true", "false", "YES", "NO", "__objc_yes", "__objc_no"],
            typeDeclarationKeywords: ["struct", "enum", "union", "@class", "@interface", "@implementation", "@protocol"],
            blockComments: GenericNativeScanner.cStyleBlockComments,
            stringDelimiters: CFamilySyntax.stringDelimiters + [
                .init("@\"", closing: "\""), .init("@'", closing: "'")
            ],
            operators: CFamilySyntax.operators,
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func tokens(in source: String) -> [SyntaxToken] {
        var identifiers = ObjectiveCIdentifierContext()
        var preprocessor = CFamilyPreprocessor()
        var aliases = CFamilyTypedefs()
        return Self.scanner.tokens(in: source, customToken: { context in
            aliases.observe(context)
            identifiers.record(context)
            if context.source[context.index] == "@" { return Self.boxedLiteral(context) }
            return preprocessor.specialToken(context)
        }, classifyIdentifier: { context, word, kind in
            if let macro = preprocessor.kind(context, word) { return macro }
            let resolved = aliases.classify(context, word, kind)
            return identifiers.kind(for: word, in: context, default: resolved)
        })
    }

    private static func boxedLiteral(_ context: GenericNativeScanner.Context) -> SyntaxToken? {
        let source = context.source
        var start = source.index(after: context.index)
        guard start < source.endIndex else { return nil }

        switch source[start] {
        case "Y", "N", "t", "f":
            let end = context.endOfWord(from: start)
            guard ["YES", "NO", "true", "false"].contains(source[start..<end]) else { return nil }
            return context.token(.boolean, to: end)
        case "(", "[", "{":
            return context.token(.operator, to: start)
        case "+", "-":
            source.formIndex(after: &start)
        default:
            break
        }

        guard start < source.endIndex, source[start].isASCII,
              source[start].isNumber || context.scanner.isFractionBeginning(in: source, at: start) else { return nil }
        return context.token(.number, to: context.endOfNumber(from: start))
    }
}
