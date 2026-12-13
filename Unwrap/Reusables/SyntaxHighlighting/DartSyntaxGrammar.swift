//
//  DartSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct DartSyntaxGrammar: InterpolatingSyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context
    private static let blockComment = GenericNativeScanner.BlockComment("/*", "*/", allowsNesting: true)

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .dart,
            keywords: [
                "abstract", "as", "assert", "async", "await", "base", "break", "case", "catch", "class",
                "const", "continue", "covariant", "default", "deferred", "do", "dynamic", "else", "enum",
                "export", "extends", "extension", "external", "factory", "final", "finally", "for", "get", "hide",
                "if", "implements", "import", "in", "interface", "is", "late", "library", "mixin", "new", "null", "of",
                "on", "operator", "part", "required", "rethrow", "return", "sealed", "set", "show", "static",
                "super", "switch", "sync", "this", "throw", "try", "typedef", "var", "when", "while", "with",
                "yield"
            ],
            builtins: ["bool", "double", "int", "num", "void"],
            typeDeclarationKeywords: ["class", "enum", "extension", "mixin", "type", "typedef"],
            lineCommentMarkers: ["//"],
            blockComments: [blockComment],
            operators: GenericNativeScanner.cStyleOperators + ["~/", "~/=", "?..", "...?"],
            additionalIdentifierStartCharacters: ["$"]
        )
    )

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        Self.scanner.tokens(
            in: source,
            customToken: { Self.specialToken($0, interpolations: interpolations) },
            classifyIdentifier: Self.kind
        )
    }

    private static func specialToken(_ context: Context, interpolations: StringInterpolations) -> SyntaxToken? {
        let text = context.source[context.index...]
        switch text.first {
        case "'", "\"", "r":
            guard let end = DartStringLiteral.end(in: text, interpolations: interpolations) else { return nil }
            return context.token(.string, to: end)
        case "[" where context.declarationKeyword == "operator" && text.hasPrefix("[]"):
            return context.token(.operator, to: text.dropFirst(text.hasPrefix("[]=") ? 3 : 2).startIndex)
        case "#" where context.index == context.source.startIndex && text.hasPrefix("#!"),
             "/" where text.hasPrefix("//!"):
            return context.token(.comment, to: text.firstIndex(where: \.isSourceNewline) ?? text.endIndex)
        case "/" where text.hasPrefix("/*!"):
            return context.token(.comment, to: context.endOfBlockComment(blockComment))
        case "#":
            return symbol(in: context)
        default:
            return nil
        }
    }

    static func endOfComment(in text: Substring) -> String.Index? {
        if text.hasPrefix("//") || text.startIndex == text.base.startIndex && text.hasPrefix("#!") {
            return text.firstIndex(where: \.isSourceNewline) ?? text.endIndex
        }
        guard text.hasPrefix("/*") else { return nil }
        let end = scanner.endOfBlockComment(blockComment, in: text.base, from: text.startIndex)
        return min(end, text.endIndex)
    }

    private static func skippingTrivia(_ text: Substring) -> Substring {
        var rest = text.drop(while: \.isWhitespace)
        while let end = endOfComment(in: rest) { rest = rest[end...].drop(while: \.isWhitespace) }
        return rest
    }

    private static func isNameStart(_ character: Character) -> Bool {
        character.isLetter || character == "_" || character == "$"
    }

    private static func symbol(in context: Context) -> SyntaxToken? {
        var rest = context.source[context.index...].dropFirst()
        let operators = ["[]=", "[]", ">>>", ">>", "<<", ">=", "<=", "==", "~/", "+", "-", "*", "/", "%", "&", "|", "^", "~", "<", ">"]
        if let name = operators.first(where: { rest.hasPrefix($0) }) {
            return context.token(.string, to: rest.dropFirst(name.count).startIndex)
        }

        guard let first = rest.first, isNameStart(first) else { return nil }
        var end = context.endOfWord(from: rest.startIndex)
        while end < rest.endIndex, rest[end] == "." {
            rest = rest[end...].dropFirst()
            guard let next = rest.first, isNameStart(next) else { break }
            end = context.endOfWord(from: rest.startIndex)
        }
        return context.token(.string, to: end)
    }

    private static func kind(_ context: Context, _ word: Substring, _ fallback: SyntaxTokenKind) -> SyntaxTokenKind {
        switch context.declarationKeyword {
        case "extension" where word == "type": return .keyword
        case "get", "set": return .property
        default: break
        }

        let rest = skippingTrivia(context.source[word.endIndex...])
        if rest.first == ":", startsArgument(context) { return .property }

        // UpperCamelCase also identifies unnamed constructors and private widget states.
        if fallback == .className || word.drop(while: { $0 == "_" }).first?.isUppercase == true { return .className }

        let isCall = rest.first == "(" || rest.first == "<" && isGenericCall(rest)
        if word != "new", [".", "?.", "..", "?.."].contains(context.previousText) {
            return isCall ? .function : .property
        }

        if fallback == .keyword {
            switch word {
            case "base", "sealed":
                return rest.hasPrefix("class") || rest.hasPrefix("mixin") ? .keyword : .identifier
            case "on" where context.declarationKeyword == "extension" || context.beforePreviousText == "extension":
                // A record type following an extension's "on" also starts with "(".
                return .keyword
            case "get", "set", "hide", "show", "on":
                if isCall { return .function }
                return rest.first.map(isNameStart) == true ? .keyword : .identifier
            case "when":
                // A guard needs an expression, including parenthesized or negated conditions.
                guard let next = rest.first, !rest.hasPrefix("!=") else { return .identifier }
                return isNameStart(next) || next.isNumber || "(!-~'\"[{".contains(next) ? .keyword : .identifier
            case "part":
                if isCall { return .function }
                return rest.hasPrefix("of") || rest.first == "'" || rest.first == "\"" ? .keyword : .identifier
            case "of":
                if isCall { return .function }
                return context.declarationKeyword == "part" ? .keyword : .identifier
            default: return .keyword
            }
        }
        return isCall ? .function : fallback
    }

    /// A colon also occurs in conditional expressions. Only the start of a
    /// parameter or record field introduces a label.
    private static func startsArgument(_ context: Context) -> Bool {
        let start = context.previous?.range.upperBound ?? context.source.startIndex
        var gap = skippingTrivia(context.source[start..<context.index])
        var preceding: Character?
        while let character = gap.popFirst() {
            preceding = character
            gap = skippingTrivia(gap)
        }
        return preceding == "(" || preceding == ","
    }

    /// Bound nesting to avoid repeatedly scanning the rest of the file
    /// when a series of type arguments or comparisons is unfinished.
    private static func isGenericCall(_ text: Substring) -> Bool {
        var expected = [Character]()
        var input = text
        while let character = input.first {
            guard expected.count <= 32 else { return false }
            switch character {
            case "<":
                expected.append(">")
            case "(":
                expected.append(")")
            case "[":
                expected.append("]")
            case "{":
                expected.append("}")
            case ">", ")", "]", "}":
                guard expected.popLast() == character else { return false }
                if expected.isEmpty { return skippingTrivia(input.dropFirst()).first == "(" }
            case "/":
                guard let end = endOfComment(in: input) else { return false }
                input = input[end...]
                continue
            default:
                guard isNameStart(character) || character.isNumber || character.isWhitespace || ".,?".contains(character) else {
                    return false
                }
            }
            input.removeFirst()
        }
        return false
    }
}
