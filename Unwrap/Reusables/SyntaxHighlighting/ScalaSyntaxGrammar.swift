//
//  ScalaSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct ScalaSyntaxGrammar: InterpolatingSyntaxGrammar {
    typealias Context = GenericNativeScanner.Context

    static let blockComment = GenericNativeScanner.BlockComment("/*", "*/", allowsNesting: true)

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .scala,
            keywords: [
                "_", "abstract", "case", "catch", "class", "def", "do", "else", "enum", "export",
                "extends", "final", "finally", "for", "forSome", "given", "if", "implicit",
                "import", "lazy", "macro", "match", "new", "null", "object", "override",
                "package", "private", "protected", "return", "sealed", "super", "then", "this", "throw", "trait",
                "try", "type", "val", "var", "while", "with", "yield"
            ],
            builtins: [
                "Any", "AnyRef", "AnyVal", "Boolean", "Byte", "Char", "Double", "Float", "Int", "Long", "Nothing",
                "Null", "Short", "Unit"
            ],
            lineCommentMarkers: ["//"],
            blockComments: [blockComment],
            additionalIdentifierStartCharacters: ["$"],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        Self.scanner.tokens(
            in: source,
            customToken: { Self.specialToken($0, interpolations: interpolations) },
            classifyIdentifier: Self.identifierKind
        )
    }

    private static func specialToken(_ context: Context, interpolations: StringInterpolations) -> SyntaxToken? {
        let source = context.source
        let start = context.index
        let input = source[start...]
        let character = source[start]

        if start == source.startIndex, input.hasPrefix("#!") {
            return context.token(.comment, to: input.prefix { !$0.isNewline }.endIndex)
        }

        if character == "'" {
            return apostrophe(context, at: start)
        }

        if input.hasPrefix("${") {
            return context.token(.operator, to: source.index(after: start))
        }

        if character == "`" {
            let end = context.endOfString(.init("`"))
            return context.token(nameKind(context, end: end), to: end)
        }

        if character == "@", let end = annotationEnd(context) {
            return context.token(.attribute, to: end)
        }

        if isOperator(character) {
            let end = operatorEnd(input)
            guard end != start else { return nil } // Let the shared scanner handle comments.
            return context.token(declaredKind(context) ?? .operator, to: end)
        }

        guard character == "\"" || isNameStart(character) else { return nil }
        let (end, mixed) = nameEnd(context, from: start)

        if end < source.endIndex, source[end] == "\"" {
            guard start == end || isInterpolator(source[start..<end]) else { return nil }
            let closing = ScalaStringScanner.end(context, quote: end, interpolations: interpolations)
            return context.token(.string, to: closing)
        }

        return mixed ? context.token(nameKind(context, end: end), to: end) : nil
    }

    // An operator suffix is part of a mixed name (size_=, unary_!, pipe_+)
    // even before a string, but a shorthand substitution stops at the underscore.
    static func nameEnd(_ context: Context, from start: String.Index) -> (end: String.Index, mixed: Bool) {
        let end = context.endOfWord(from: start)
        let word = context.source[start..<end]
        guard word.last == "_", word != "_" else { return (end, false) }
        let suffixEnd = operatorEnd(context.source[end...])
        return (suffixEnd, suffixEnd > end)
    }

    static func isInterpolator(_ prefix: Substring) -> Bool {
        let name = String(prefix)
        return !scanner.configuration.keywords.contains(name) && !scanner.configuration.booleans.contains(name)
    }

    static func isNameStart(_ character: Character) -> Bool {
        character.isLetter || character == "_" || character == "$"
    }

    private static func isOperator(_ character: Character) -> Bool {
        if character.isASCII { return "!#%&*+-/:<=>?@\\^|~".contains(character) }
        let category = character.unicodeScalars.first?.properties.generalCategory
        return category == .mathSymbol || category == .otherSymbol
    }

    private static func operatorEnd(_ input: Substring) -> String.Index {
        var tail = input
        while let character = tail.first, isOperator(character), !tail.hasPrefix("//"), !tail.hasPrefix("/*") {
            tail.removeFirst()
        }
        return tail.startIndex
    }

    // A Scala 2 symbol ('key) has no closing quote. In Scala 3, '{ and '[
    // introduce quoted code, except in complete characters such as '{'.
    static func apostrophe(_ context: Context, at index: String.Index) -> SyntaxToken {
        let source = context.source
        let start = source.index(after: index)
        guard start < source.endIndex else { return scanner.token(.string, index..<start) }
        let character = source[start]
        let next = source.index(after: start)
        if character != "\\", !character.isNewline, next < source.endIndex, source[next] == "'" {
            return scanner.token(.string, index..<source.index(after: next))
        }
        if character == "{" || character == "[" {
            return scanner.token(.operator, index..<start)
        }
        if isNameStart(character) {
            return scanner.token(.string, index..<context.endOfWord(from: start))
        }
        if character != "\\", isOperator(character) {
            return scanner.token(.string, index..<operatorEnd(source[start...]))
        }
        return scanner.token(.string, index..<scanner.endOfString(.init("'"), in: source, from: index))
    }

    private static func annotationEnd(_ context: Context) -> String.Index? {
        if context.beforePreviousText == "case" || context.beforePreviousText == "val" { return nil }
        let source = context.source
        var end = context.index
        repeat {
            let start = source.index(after: end)
            guard start < source.endIndex, isNameStart(source[start]) else { break }
            end = context.endOfWord(from: start)
        } while end < source.endIndex && source[end] == "."
        return end == context.index ? nil : end
    }

    private static func declaredKind(_ context: Context) -> SyntaxTokenKind? {
        guard let keyword = context.declarationKeyword else { return nil }
        if keyword == "def" { return .function }
        if scanner.configuration.typeDeclarationKeywords.contains(keyword) { return .className }
        return nil
    }

    private static func nameKind(_ context: Context, end: String.Index) -> SyntaxTokenKind {
        if let kind = declaredKind(context) { return kind }
        let next = context.nextNonWhitespace(after: end)
        if next == "(" || next == "{" || next == "[" { return .function }
        return context.previousText == "." ? .property : .identifier
    }

    private static func identifierKind(
        _ context: Context, word: Substring, fallback: SyntaxTokenKind
    ) -> SyntaxTokenKind {
        guard fallback == .identifier || fallback == .property || fallback == .function else { return fallback }
        if let kind = declaredKind(context) { return kind }
        if fallback == .function, context.declarationKeyword == "new" || context.declarationKeyword == "extends" {
            return .className
        }
        let tail = context.source[word.endIndex...].drop { $0.isWhitespace && !$0.isNewline }
        let next = tail.first

        // Soft keywords can also be ordinary method, parameter and member names.
        if context.previousText != ".", context.declarationKeyword != "val", context.declarationKeyword != "var" {
            switch word {
            case "extension":
                if next == "(" || next == "[" { return .keyword }
            case "as", "derives", "end", "erased", "infix", "inline", "opaque", "open", "transparent", "using":
                if let next, isNameStart(next) || next == "`" { return .keyword }
            default:
                break
            }
        }

        if next == "{" || next == "[" { return .function }
        if fallback == .property, next == ":", isColonCall(context, after: tail.dropFirst()) {
            return .function
        }
        return fallback
    }

    // Scala 3 permits both xs.map: x => ... and an indented block after
    // the colon. Keep ordinary type ascriptions such as item.count: Int.
    private static func isColonCall(_ context: Context, after colon: Substring) -> Bool {
        let argument = colon.drop { $0.isWhitespace && !$0.isNewline }
        guard let first = argument.first else { return false }
        if first.isNewline { return true }
        guard isNameStart(first) else { return false }
        let end = context.endOfWord(from: argument.startIndex)
        return argument[end...].drop { $0.isWhitespace && !$0.isNewline }.hasPrefix("=>")
    }
}
