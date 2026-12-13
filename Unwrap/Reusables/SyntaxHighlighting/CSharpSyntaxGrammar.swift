//
//  CSharpSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct CSharpSyntaxGrammar: InterpolatingSyntaxGrammar {
    private static let declarations: Set<String> = ["class", "enum", "interface", "namespace", "new", "record", "struct"]
    private static let contextual: Set<String> = [
        "add", "alias", "allows", "and", "ascending", "async", "await", "by", "descending",
        "equals", "extension", "field", "file", "from", "get", "global", "group", "init", "into", "join",
        "let", "managed", "nameof", "not", "notnull", "on", "or", "orderby", "partial", "record",
        "remove", "required", "scoped", "select", "set", "unmanaged", "value", "var", "when", "where",
        "with", "yield"
    ]

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .cSharp,
            keywords: contextual.union([
                "abstract", "as", "base", "break", "case", "catch", "checked", "class", "const",
                "continue", "decimal", "default", "delegate", "do", "else", "enum", "event", "explicit",
                "extern", "finally", "fixed", "for", "foreach", "goto", "if", "implicit", "in",
                "interface", "internal", "is", "lock", "namespace", "new", "null", "operator", "out",
                "override", "params", "private", "protected", "public", "readonly", "ref", "return",
                "sealed", "sizeof", "stackalloc", "static", "string", "struct", "switch", "this",
                "throw", "try", "typeof", "unchecked", "unsafe", "using", "virtual", "void", "volatile",
                "while"
            ]),
            builtins: [
                "bool", "byte", "char", "double", "dynamic", "float", "int", "long", "nint", "nuint",
                "object", "sbyte", "short", "uint", "ulong", "ushort"
            ],
            typeDeclarationKeywords: declarations,
            lineCommentMarkers: ["//"],
            blockComments: GenericNativeScanner.cStyleBlockComments,
            operators: [
                ">>>=", "<<=", ">>=", "??=", "=>", "->", "::", "++", "--", "==", "!=", "<=", ">=",
                "&&", "||", "??", "?.", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<",
                ">>>", ">>", ".."
            ],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        var initializers = CSharpInitializerContext()
        return Self.scanner.tokens(
            in: source,
            customToken: { Self.specialToken($0, interpolations: interpolations, initializers: &initializers) },
            classifyIdentifier: { Self.identifier($0, $1, $2, startsMember: initializers.startsMember($0)) }
        )
    }

    /// For recovery from an unclosed interpolation, distinguish declarations
    /// like "int n =" from expression continuations like "int.Parse" or "is int n".
    static func beginsStatement(_ line: Substring) -> Bool {
        let text = line.drop(while: \.isWhitespace)
        let word = text.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        if ["return", "public", "private", "protected", "internal", "const"].contains(word) { return true }
        guard word == "var" || word == "void" || word == "string" || word == "decimal" ||
                scanner.configuration.builtins.contains(String(word)) else { return false }

        let name = text[word.endIndex...].drop(while: \.isWhitespace).prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "@" }
        guard !name.isEmpty else { return false }
        let rest = text[name.endIndex...].drop(while: \.isWhitespace)
        return rest.first == "(" || rest.first == ";" ||
            rest.first == "=" && !rest.hasPrefix("==") && !rest.hasPrefix("=>")
    }

    private static func specialToken(
        _ context: GenericNativeScanner.Context,
        interpolations: StringInterpolations,
        initializers: inout CSharpInitializerContext
    ) -> SyntaxToken? {
        initializers.observe(context)
        let source = context.source
        let index = context.index
        switch source[index] {
        case "?":
            guard source[index...].hasPrefix("?[") else { return nil }
            let end = source.index(index, offsetBy: 2)
            // A nullable array element type, such as int?[], has no index.
            if let next = context.nextNonWhitespace(after: end), next == "]" || next == "," { return nil }
            initializers.openArguments()
            return context.token(.operator, to: end)
        case "#":
            guard source[..<index].last(where: { !$0.isWhitespace || $0.isNewline })?.isNewline != false else { return nil }
            let rest = source[index...].dropFirst().drop(while: { $0.isWhitespace && !$0.isNewline })
            guard rest.first?.isLetter == true else { return nil }
            return context.token(.directive, to: context.endOfWord(from: rest.startIndex))
        case "@":
            let start = source.index(after: index)
            if start < source.endIndex, source[start].isLetter || source[start] == "_" {
                let end = context.endOfWord(from: start)
                let kind = identifier(context, source[index..<end], .identifier, startsMember: initializers.startsMember(context))
                return context.token(kind, to: end)
            }
            fallthrough
        case "$", "'", "\"":
            if source[index] == "$", source[..<index].last == "$" { return nil }
            guard let end = CSharpStringLiteral.end(in: source[index...], interpolations: interpolations) else { return nil }
            return context.token(.string, to: end)
        default:
            return nil
        }
    }

    private static func identifier(
        _ context: GenericNativeScanner.Context,
        _ word: Substring,
        _ fallback: SyntaxTokenKind,
        startsMember: Bool
    ) -> SyntaxTokenKind {
        let preceding = context.previousText
        let rest = context.source[context.nextCodeIndex(after: word.endIndex)...]
        let called = rest.first == "(" || rest.first == "<" && isGenericCall(rest)

        if word.first?.isUppercase == true, isAttribute(context, followedBy: rest.first) {
            return .attribute
        }

        if preceding == "." || preceding == "?." || preceding == "->" {
            if preceding == ".", context.beforePrevious?.kind == .className, isQualifiedType(context) { return .className }
            if called { return .function }
            if preceding == ".", context.beforePrevious?.kind == .className, fallback == .className,
               rest.first == "." || rest.first == "<" || rest.first?.isLetter == true || context.beforePreviousText == "System" {
                return .className
            }
            return .property
        }

        if startsMember, rest.first == "=", !rest.hasPrefix("=="), !rest.hasPrefix("=>") { return .property }

        if fallback == .keyword, contextual.contains(String(word)) {
            if isKeyword(word, in: context, followedBy: rest) { return .keyword }
            return called ? .function : .identifier
        }

        if fallback == .keyword || fallback == .builtin || fallback == .boolean { return fallback }
        if called, context.beforePreviousText == "delegate" { return .className }
        // The last colored token can still be "new" inside new(...) or new[] { ... }.
        if context.previous?.kind == .keyword, declarations.contains(String(preceding)),
           let last = context.source[..<context.index].last(where: { !$0.isWhitespace }), !"{([".contains(last) {
            return .className
        }
        if rest.first == "{" {
            let accessor = rest.dropFirst().drop(while: \.isWhitespace).prefix(while: \.isLetter)
            if ["get", "set", "init", "add", "remove"].contains(accessor) { return .property }
        }
        return called ? .function : fallback
    }

    private static func isKeyword(
        _ word: Substring,
        in context: GenericNativeScanner.Context,
        followedBy rest: Substring
    ) -> Bool {
        switch word {
        case "add", "remove", "get", "set", "init":
            if rest.first == "{" || rest.hasPrefix("=>") { return true }
            guard rest.first == ";" else { return false }
            let last = context.source[..<context.index].last(where: { !$0.isWhitespace })
            return last == "{" || last == ";" || last == "}" || ["private", "protected", "internal", "readonly"].contains(context.previousText)
        case "field", "value":
            return isAccessorReference(word, in: context)
        case "global": return rest.hasPrefix("::") || rest.hasPrefix("using")
        case "from", "file", "record", "partial", "join", "into", "yield", "required", "let", "scoped":
            guard let next = rest.first else { return true }
            return next.isLetter || next == "_" || next == "@" || rest.hasPrefix("/*") || rest.hasPrefix("//")
        case "with": return rest.first == "{"
        case "nameof": return rest.first == "("
        case "extension": return rest.first == "(" || rest.first == "<"
        case "alias": return context.previousText == "extern"
        case "ascending", "descending": return context.previousText != "var"
        case "managed", "unmanaged", "notnull": return context.previousText == ":" || context.previousText == "*"
        default:
            guard let next = rest.first else { return true }
            return !";,=.)]".contains(next)
        }
    }

    private static func isAccessorReference(_ word: Substring, in context: GenericNativeScanner.Context) -> Bool {
        var prefix = context.source[..<context.index]
        for _ in 0..<128 {
            guard let character = prefix.popLast(), character != ";", character != "}" else { return false }
            if character == ">", prefix.last == "=" {
                prefix.removeLast()
            } else if character != "{" {
                continue
            }
            let accessor = takeLastWord(&prefix)
            if accessor == "set" || accessor == "init" { return true }
            if word == "field" { return accessor == "get" }
            return accessor == "add" || accessor == "remove"
        }
        return false
    }

    /// Keep namespace components and the constructed type together, while
    /// ending that context at a call, as in new Library.Book().Title.
    private static func isQualifiedType(_ context: GenericNativeScanner.Context) -> Bool {
        var prefix = context.source[..<context.index]
        for _ in 0..<16 {
            while prefix.last?.isWhitespace == true { prefix.removeLast() }
            guard prefix.last == "." else {
                return ["using", "namespace", "new", "static"].contains(takeLastWord(&prefix))
            }
            prefix.removeLast()
            if takeLastWord(&prefix).isEmpty { return false }
        }
        return false
    }

    private static func takeLastWord(_ input: inout Substring) -> Substring {
        while input.last?.isWhitespace == true { input.removeLast() }
        let end = input.endIndex
        while let last = input.last, last.isLetter || last.isNumber || last == "_" { input.removeLast() }
        return input.base[input.endIndex..<end]
    }

    /// Match the type argument list before a call without mistaking comparisons
    /// for method invocations. Bound the lookahead on incomplete source.
    private static func isGenericCall(_ rest: Substring) -> Bool {
        var depth = 0
        for index in rest.indices.prefix(256) {
            let character = rest[index]
            if character == "<" {
                depth += 1
            } else if character == ">" {
                depth -= 1
                if depth == 0 {
                    let tail = rest[rest.index(after: index)...]
                    return tail.first(where: { !$0.isWhitespace }) == "("
                }
            } else if !character.isLetter && !character.isNumber && !character.isWhitespace && !"@_.,?[]*:()".contains(character) {
                return false
            }
        }
        return false
    }
}

nonisolated extension CSharpSyntaxGrammar {
    /// An attribute list starts at a declaration boundary. An indexer also
    /// uses brackets and can contain a call, as in data[Find(key)].
    private static func isAttribute(_ context: GenericNativeScanner.Context, followedBy next: Character?) -> Bool {
        guard let next, "(<],".contains(next) else { return false }
        var prefix = context.source[..<context.index]
        guard let last = prefix.last(where: { !$0.isWhitespace }), "[,:.".contains(last) else { return false }
        var argumentDepth = 0
        for _ in 0..<128 {
            guard let character = prefix.popLast() else { return false }
            if character == ")" { argumentDepth += 1 }
            if argumentDepth > 0 {
                if character == "(" { argumentDepth -= 1 }
                continue
            }
            if character == "[" {
                let boundary = prefix.last { !$0.isWhitespace || $0.isNewline }
                if let boundary, !boundary.isNewline, !"{(,;}]".contains(boundary) { return false }
                if boundary?.isNewline == true, prefix.last(where: { !$0.isWhitespace }) == "=" { return false }
                return precedesDeclaration(context)
            }
            if !character.isWhitespace && !character.isLetter && !character.isNumber && !"@_.,:".contains(character) {
                return false
            }
        }
        return false
    }

    /// An argument can start with either an attribute or a collection. Look
    /// through the list, ignoring brackets inside literals and comments.
    private static func precedesDeclaration(_ context: GenericNativeScanner.Context) -> Bool {
        let source = context.source
        var text = source[context.index...].prefix(1_024)
        var depth = 1
        while let first = text.first {
            if text.hasPrefix("/*") {
                guard let close = text.dropFirst(2).firstRange(of: "*/") else { return false }
                text = text[close.upperBound...]
            } else if text.hasPrefix("//") {
                text = text.drop { !$0.isSourceNewline }
            } else if "\"'@$".contains(first), let end = CSharpStringLiteral.end(in: text, interpolations: StringInterpolations()) {
                text = text[end...]
            } else {
                text.removeFirst()
                if first == "[" { depth += 1 }
                if first == "]" {
                    depth -= 1
                    if depth == 0 {
                        // Assembly and module attributes can stand alone.
                        guard let next = CFamilySyntax.nextSignificantCharacter(in: source, after: text.startIndex) else { return true }
                        return next.isLetter || "_@[".contains(next)
                    }
                }
            }
        }
        return false
    }
}
