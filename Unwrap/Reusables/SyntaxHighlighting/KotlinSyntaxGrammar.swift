//
//  KotlinSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct KotlinSyntaxGrammar: InterpolatingSyntaxGrammar {
    static let blockComment = GenericNativeScanner.BlockComment("/*", "*/", allowsNesting: true)
    private static let labelKeywords: Set<Substring> = ["break", "continue", "return", "super", "this"]
    private static let annotationTargets: Set<Substring> = [
        "all", "delegate", "field", "file", "get", "param", "property", "receiver", "set", "setparam"
    ]
    private static let modifiers: Set<Substring> = [
        "abstract", "actual", "by", "const", "crossinline", "expect", "external", "final", "import",
        "infix", "inline", "inner", "internal", "lateinit", "noinline", "open", "operator", "out",
        "override", "private", "protected", "public", "reified", "sealed", "suspend", "tailrec", "vararg", "where"
    ]

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .kotlin,
            keywords: [
                "as", "break", "class", "continue", "do", "else", "for", "fun", "if", "in", "interface",
                "is", "null", "object", "package", "return", "super", "this", "throw", "try", "typealias",
                "typeof", "val", "var", "when", "while"
            ],
            builtins: [
                "Any", "Boolean", "Byte", "Char", "Double", "Float", "Int", "Long", "Nothing", "Short",
                "UByte", "UInt", "ULong", "UShort", "Unit"
            ],
            classNames: ["Array", "List", "Map", "Result", "Sequence", "Set", "String"],
            typeDeclarationKeywords: ["interface", "object", "typealias"],
            blockComments: [blockComment],
            operators: [
                "===", "!==", "..<", "->", "::", "++", "--", "==", "!=", "<=", ">=", "&&", "||",
                "?.", "?:", "!!", "+=", "-=", "*=", "/=", "%=", ".."
            ],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        // Only an accessor introduces the implicit backing field. Keep its scope
        // across nested blocks, and end expression getters at the next declaration.
        var accessorDepth: Int?
        return Self.scanner.tokens(in: source, customToken: { context in
            if let depth = accessorDepth {
                let character = source[context.index]
                if (character == "}" && context.braceDepth <= depth + 1) || (character == ";" && context.braceDepth <= depth) {
                    accessorDepth = nil
                }
            }
            return Self.specialToken(context, interpolations: interpolations)
        }, classifyIdentifier: { context, word, original in
            let kind = Self.kind(context, word, original)
            if kind == .keyword {
                if word == "get" || word == "set" {
                    accessorDepth = context.braceDepth
                } else if let depth = accessorDepth, context.braceDepth <= depth, ["val", "var", "fun", "class", "object", "interface"].contains(word) {
                    accessorDepth = nil
                }
            }
            if word == "field", kind == .identifier, accessorDepth != nil { return .keyword }
            return kind
        })
    }

    private static func specialToken(_ context: GenericNativeScanner.Context, interpolations: StringInterpolations) -> SyntaxToken? {
        let input = context.source[context.index...]
        switch context.source[context.index] {
        case "\"", "'", "$":
            guard let end = KotlinStringLiteral.end(in: context, interpolations: interpolations) else { return nil }
            return context.token(.string, to: end)
        case "`":
            let end = context.endOfString(.init("`", escapeCharacter: nil))
            let name = context.source[context.index..<end]
            return context.token(kind(context, name, .identifier), to: end)
        case "@":
            return annotationOrLabel(context, input: input)
        case "/" where input.hasPrefix("//"), "#" where context.index == context.source.startIndex && input.hasPrefix("#!"):
            return context.token(.comment, to: input.prefix { !$0.isSourceNewline }.endIndex)
        case "/" where input.hasPrefix("/*!") || input.hasPrefix("/**/"):
            return context.token(.comment, to: context.endOfBlockComment(blockComment))
        case "!" where input.hasPrefix("!in") || input.hasPrefix("!is"):
            let tail = input.dropFirst(3)
            if let next = tail.first, next.isLetter || next.isNumber || next == "_" { return nil }
            return context.token(.operator, to: tail.startIndex)
        case "a" where input.hasPrefix("as?"):
            return context.token(.operator, to: input.dropFirst(3).startIndex)
        case let character where character.isLetter || character == "_":
            let end = context.endOfWord(from: context.index)
            if end < context.source.endIndex, context.source[end] == "@",
               !labelKeywords.contains(context.source[context.index..<end]) {
                return context.token(.identifier, to: context.source.index(after: end))
            }
        default:
            break
        }
        return nil
    }

    private static func annotationOrLabel(_ context: GenericNativeScanner.Context, input: Substring) -> SyntaxToken? {
        let name = input.dropFirst()
        guard let first = name.first, first.isLetter || first == "_" else { return nil }
        var end = context.endOfWord(from: name.startIndex)
        if context.previous?.range.upperBound == context.index, labelKeywords.contains(context.previousText) {
            return context.token(.identifier, to: end)
        }

        // A use-site target precedes the qualified annotation name, as in @get:pkg.Name.
        var allowsTarget = annotationTargets.contains(context.source[name.startIndex..<end])
        while end < input.endIndex, input[end] == "." || (allowsTarget && input[end] == ":") {
            let next = input.index(after: end)
            guard next < input.endIndex, input[next].isLetter || input[next] == "_" else { break }
            end = context.endOfWord(from: next)
            allowsTarget = false
        }
        return context.token(.attribute, to: end)
    }

    private static func kind(_ context: GenericNativeScanner.Context, _ word: Substring, _ kind: SyntaxTokenKind) -> SyntaxTokenKind {
        guard kind == .identifier || kind == .function || kind == .property || kind == .className else { return kind }
        if let declaration = context.declarationKeyword {
            // A class literal such as User::class doesn't introduce a type name.
            if declaration == "class", context.beforePreviousText != "::" { return .className }
            if scanner.configuration.typeDeclarationKeywords.contains(declaration) { return .className }
            if declaration == "val" || declaration == "var" { return .identifier }
        }
        let tail = skippingTrivia(in: context.source, from: word.endIndex)
        if kind == .className {
            // Compose calls such as Column { ... } can start with an uppercase letter.
            // A type in a return clause or an inheritance list still names a class.
            guard tail.first == "{" else { return kind }
            let before = context.source[..<word.startIndex].last { !$0.isWhitespace }
            if let before, !"{=;()}".contains(before) { return kind }
        }
        let member = context.previousText == "." || context.previousText == "?."
        if !member, context.declarationKeyword != "fun", isContextualKeyword(word, followedBy: tail, previous: context.previousText) {
            return .keyword
        }
        if tail.first == "(" || tail.first == "{" || isGenericCall(tail) { return .function }
        return member ? .property : kind
    }

    private static func skippingTrivia(in source: String, from index: String.Index) -> Substring {
        var tail = source[index...].drop(while: \.isWhitespace)
        while tail.hasPrefix("/*") {
            let end = scanner.endOfBlockComment(blockComment, in: source, from: tail.startIndex)
            tail = source[end...].drop(while: \.isWhitespace)
        }
        return tail
    }

    private static func isContextualKeyword(_ word: Substring, followedBy tail: Substring, previous: Substring) -> Bool {
        switch word {
        case "get", "set":
            if ["private", "protected", "internal", "public"].contains(previous) { return true }
            guard tail.first == "(", let end = tail.prefix(128).firstIndex(of: ")") else { return false }
            let body = tail[tail.index(after: end)...].drop(while: \.isWhitespace)
            return body.first == "{" || body.first == ":" || (body.first == "=" && !body.hasPrefix("=="))
        case "init", "finally": return tail.first == "{"
        case "constructor", "catch": return tail.first == "("
        case "dynamic": return true
        case "suspend" where tail.first == "(": return true
        case "value", "annotation", "enum", "data", "companion":
            let next = tail.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
            return next == "class" || (word == "data" || word == "companion") && next == "object"
        default:
            return modifiers.contains(word) && (tail.first?.isLetter == true || tail.first == "`" || tail.first == "@")
        }
    }

    // Bound lookahead for incomplete input with repeated '<' characters.
    private static func isGenericCall(_ tail: Substring) -> Bool {
        guard tail.first == "<" else { return false }
        var rest = tail.prefix(512)
        var depth = 0
        while let character = rest.popFirst() {
            switch character {
            case "<": depth += 1
            case "-" where rest.first == ">": rest.removeFirst()
            case ">":
                depth -= 1
                if depth == 0 {
                    let next = rest.first { !$0.isWhitespace }
                    return next == "(" || next == "{"
                }
            case "=", "{", "}", ";", "&", "|": return false
            default: break
            }
        }
        return false
    }
}
