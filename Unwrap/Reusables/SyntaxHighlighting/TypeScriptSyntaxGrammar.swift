//
//  TypeScriptSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct TypeScriptSyntaxGrammar: SyntaxGrammar {
    private static let contextualKeywords: Set<Substring> = [
        "abstract", "accessor", "as", "asserts", "declare", "from", "get", "infer", "is",
        "keyof", "module", "namespace", "of", "out", "override", "readonly", "satisfies",
        "set", "type", "unique", "using"
    ]

    private static let keywords = JavaScriptSyntaxGrammar.keywords
        .union(contextualKeywords.map(String.init))
        .union(["constructor", "enum", "implements", "interface", "private", "protected", "public"])

    private static let memberModifiers: Set<Substring> = [
        "abstract", "accessor", "declare", "override", "private", "protected", "public", "readonly", "static"
    ]

    private static let builtins = JavaScriptSyntaxGrammar.builtins.union([
        "any", "bigint", "boolean", "never", "number", "object", "string", "symbol", "unknown",
        "ArrayLike", "AsyncIterable", "Awaited", "Capitalize", "ConstructorParameters", "Exclude",
        "Extract", "InstanceType", "Iterable", "Iterator", "Lowercase", "NoInfer", "NonNullable",
        "Omit", "OmitThisParameter", "Parameters", "Partial", "Pick", "PromiseLike", "PropertyKey",
        "Readonly", "ReadonlyArray", "ReadonlyMap", "ReadonlySet", "Record", "Required", "ReturnType",
        "ThisParameterType", "ThisType", "Uncapitalize", "Uppercase"
    ])

    static func scanner(language: SyntaxLanguage = .typescript) -> GenericNativeScanner {
        GenericNativeScanner(
            configuration: .init(
                language: language,
                keywords: keywords,
                builtins: builtins,
                typeDeclarationKeywords: ["class", "enum", "interface", "module", "namespace", "type"],
                functionDeclarationKeywords: ["function"],
                lineCommentMarkers: ["//"],
                blockComments: GenericNativeScanner.cStyleBlockComments,
                stringDelimiters: GenericNativeScanner.cStyleStrings,
                operators: GenericNativeScanner.cStyleOperators,
                additionalIdentifierStartCharacters: ["$"],
                classifiesCapitalizedIdentifiersAsClasses: true
            )
        )
    }

    func tokens(in source: String) -> [SyntaxToken] {
        var javascript = JavaScriptLexing()
        let tokens = Self.scanner().tokens(
            in: source,
            customToken: { javascript.specialToken($0) },
            classifyIdentifier: { Self.kind($0, $1, $2, inMemberList: javascript.inMemberList) }
        )
        return javascript.highlightingTemplates(in: tokens)
    }

    static func kind(
        _ context: GenericNativeScanner.Context,
        _ word: Substring,
        _ fallback: SyntaxTokenKind,
        inMemberList: Bool
    ) -> SyntaxTokenKind {
        let kind = JavaScriptLexing.kind(context, word, fallback)
        var tail = context.source[context.nextCodeIndex(after: word.endIndex)...]

        if tail.first == "=", followsMemberModifier(context) { return .property }

        // In an interface even a reserved word like delete can name a method.
        // Require a return type to distinguish it from a statement such as if (...).
        if kind == .keyword, tail.first == "(", word != "new", word != "constructor",
           isMember(context, inMemberList: inMemberList),
           let end = endOfGroup(in: context.source, from: tail.startIndex, opening: "(", closing: ")"),
           context.nextNonWhitespace(after: end) == ":" {
            return .function
        }

        if tail.first == "?" || tail.first == "!" || tail.first == ":", isMember(context, inMemberList: inMemberList) {
            if tail.first == ":" { return .property }
            let signature = tail.dropFirst().drop(while: \.isWhitespace)
            if signature.first == ":" { return .property }
            if tail.first == "?", tail.startIndex == word.endIndex {
                if signature.first == "(" { return .function }
                if signature.first == "<" { tail = signature }
            }
        }

        // JavaScript already distinguishes the separator in a for-of header
        // from an ordinary call to a function named of.
        if word == "of", kind == .keyword { return .keyword }

        if tail.first == "<" || tail.hasPrefix("?.<") {
            let start = tail.first == "<" ? tail.startIndex : tail.dropFirst(2).startIndex
            if kind != .builtin, kind != .keyword || contextualKeywords.contains(word),
               let end = endOfTypeArguments(in: context.source, from: start),
               context.nextNonWhitespace(after: end) == "(" {
                return context.previousText == "new" ? .className : .function
            }
        }

        if context.previous?.kind == .keyword, context.previousText == "declare", word == "global" {
            return .keyword
        }

        guard kind == .keyword, contextualKeywords.contains(word) else { return kind }

        // Contextual keywords can also name bindings, parameters and functions.
        guard let next = tail.first else { return .identifier }
        if next == "(" {
            return hasGroupedTypeOperand(context, word: word, opening: tail.startIndex) ? .keyword : .function
        }
        if next == "-", ["as", "is", "satisfies"].contains(word) { return .keyword }
        if "=:;,.?!)]}|&+-".contains(next) { return .identifier }
        return .keyword
    }

    private static func followsMemberModifier(_ context: GenericNativeScanner.Context) -> Bool {
        context.braceDepth > 0 && context.previous?.kind == .keyword && memberModifiers.contains(context.previousText)
    }

    /// A type annotation also follows a local or parameter. Require a member
    /// position before treating an annotation as a property declaration.
    private static func isMember(_ context: GenericNativeScanner.Context, inMemberList: Bool) -> Bool {
        guard context.braceDepth > 0 else { return false }
        if followsMemberModifier(context) { return true }

        let prefix = context.source[..<context.index]
        switch context.separator {
        case "{", ";", "}":
            return true
        case "(", "[":
            return false
        case ",":
            return inMemberList
        default:
            return prefix.last { !$0.isWhitespace || $0.isNewline }?.isNewline == true
        }
    }
}
