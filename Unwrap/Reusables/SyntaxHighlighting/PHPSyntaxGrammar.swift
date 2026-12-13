//
//  PHPSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct PHPSyntaxGrammar: InterpolatingSyntaxGrammar {
    typealias Context = GenericNativeScanner.Context

    private static let builtinVariables: Set<Substring> = [
        "this", "GLOBALS", "_SERVER", "_GET", "_POST", "_FILES", "_COOKIE",
        "_SESSION", "_REQUEST", "_ENV"
    ]

    private static let builtinConstants: Set<Substring> = [
        "PHP_VERSION", "PHP_VERSION_ID", "PHP_OS", "PHP_OS_FAMILY", "PHP_SAPI", "PHP_EOL",
        "PHP_INT_MAX", "PHP_INT_MIN", "PHP_INT_SIZE", "PHP_FLOAT_MAX", "PHP_FLOAT_MIN",
        "DIRECTORY_SEPARATOR", "PATH_SEPARATOR", "STDIN", "STDOUT", "STDERR"
    ]

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .php,
            keywords: [
                "__halt_compiler", "abstract", "and", "array", "as", "break", "callable", "case", "catch", "class",
                "clone", "const", "continue", "declare", "default", "die", "do", "echo", "else",
                "elseif", "empty", "enddeclare", "endfor", "endforeach", "endif", "endswitch",
                "endwhile", "enum", "eval", "exit", "extends", "final", "finally", "fn", "for",
                "foreach", "function", "global", "goto", "if", "implements", "include",
                "include_once", "instanceof", "insteadof", "interface", "isset", "list", "match",
                "namespace", "new", "null", "or", "print", "private", "protected", "public",
                "readonly", "require", "require_once", "return", "static", "switch", "throw", "trait",
                "try", "unset", "use", "var", "while", "xor", "yield"
            ],
            builtins: [
                "bool", "float", "int", "iterable", "mixed", "never", "object", "parent", "self", "string", "void",
                "__CLASS__", "__DIR__", "__FILE__", "__FUNCTION__", "__LINE__", "__METHOD__",
                "__NAMESPACE__", "__PROPERTY__", "__TRAIT__"
            ],
            typeDeclarationKeywords: ["class", "enum", "extends", "implements", "instanceof", "interface", "new", "trait"],
            blockComments: GenericNativeScanner.cStyleBlockComments,
            stringDelimiters: [
                .init("'", allowsNewlines: true),
                .init("b'", closing: "'", allowsNewlines: true),
                .init("B'", closing: "'", allowsNewlines: true)
            ],
            operators: ["<=>", "<>", ".=", "|>", "\\"] + GenericNativeScanner.cStyleOperators.filter {
                ![">>>=", ">>>", "&&=", "||=", "?.", ".."].contains($0)
            },
            variablePrefixes: ["$"],
            isCaseInsensitive: true,
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        var attributeDepth = 0
        // Look up the last possible interpolation end once so several unfinished
        // strings never need to search the same suffix for a closing brace.
        let lastBrace = source.lastIndex(of: "}") ?? source.startIndex
        return Self.scanner.tokens(
            in: source,
            customToken: { Self.specialToken($0, attributeDepth: &attributeDepth, interpolations: interpolations, lastBrace: lastBrace) },
            classifyIdentifier: { context, word, fallback in
                if attributeDepth == 1 {
                    // Recover at a declaration when the closing bracket is missing.
                    if fallback != .keyword || context.previousText == "\\" || context.previousText == "#[" {
                        return .attribute
                    }
                    attributeDepth = 0
                }
                return Self.kind(context, word: word, fallback: fallback)
            }
        )
    }

    static func variableKind(_ name: Substring) -> SyntaxTokenKind {
        builtinVariables.contains(name) ? .builtin : .variable
    }

    // PHP accepts every byte above ASCII in a label, including UTF-8
    // punctuation and whitespace. Only ASCII digits are restricted to the tail.
    static func identifier(in text: Substring) -> Substring? {
        func isStart(_ character: Character) -> Bool {
            guard let first = character.unicodeScalars.first else { return false }
            return !first.isASCII || first == "_" || first.properties.isAlphabetic
        }

        guard let first = text.first, isStart(first) else { return nil }
        return text.prefix { isStart($0) || $0.isNumber }
    }

    private static func specialToken(
        _ context: Context, attributeDepth: inout Int, interpolations: StringInterpolations, lastBrace: String.Index
    ) -> SyntaxToken? {
        let source = context.source
        let start = context.index
        let text = source[start...]
        let character = source[start]

        if character == "<", let end = endOfOpeningTag(text) {
            return context.token(.tag, to: end)
        }

        // Snippets without tags are PHP. Between PHP blocks, even quotes and
        // comment markers are ordinary template text.
        if context.previousText == "?>" || (context.previous == nil && character == "<" && !text.hasPrefix("<<<")) {
            let end = text.indices.first { source[$0] == "<" && endOfOpeningTag(source[$0...]) != nil }
            if let end {
                return context.token(.plain, to: end)
            } else if context.previousText == "?>" {
                return context.token(.plain, to: source.endIndex)
            }
        }

        if text.hasPrefix("?>") {
            attributeDepth = 0
            return context.token(.tag, to: text.dropFirst(2).startIndex)
        }

        if text.hasPrefix("#[") {
            attributeDepth = 1
            return context.token(.attribute, to: text.dropFirst(2).startIndex)
        }

        // Only the outer level contains attribute names. Arguments can contain
        // arrays and nested calls, including commas of their own.
        if attributeDepth > 0 {
            switch character {
            case "(", "[": attributeDepth += 1
            case ")", "]": attributeDepth -= 1
            default: break
            }
        }

        if character == "#" || text.hasPrefix("//") {
            let end = text.indices.first { source[$0].isNewline || source[$0...].hasPrefix("?>") }
            let isDocumentation = text.hasPrefix("///") || text.hasPrefix("//!")
            return context.token(isDocumentation ? .documentationComment : .comment, to: end ?? source.endIndex)
        }

        if isMember(context), let member = identifier(in: text) {
            return context.token(kind(context, word: member, fallback: .identifier), to: member.endIndex)
        }

        switch character {
        case "@":
            return context.token(.operator, to: source.index(after: start))
        case "$":
            if text.hasPrefix("$$") || text.hasPrefix("${") { return context.token(.operator, to: source.index(after: start)) }
            if let name = identifier(in: text.dropFirst()) {
                return context.token(variableKind(name), to: name.endIndex)
            }
        case "p", "P":
            let end = context.endOfWord(from: start)
            let suffix = text[end...].prefix(5)
            if suffix.lowercased() == "(set)", ["public", "protected", "private"].contains(text[..<end].lowercased()) {
                return context.token(.keyword, to: suffix.endIndex)
            }
        case "<", "b", "B", "\"", "`":
            return stringLiteral(context, interpolations: interpolations, lastBrace: lastBrace)
        default:
            break
        }

        return nil
    }

    private static func endOfOpeningTag(_ text: Substring) -> String.Index? {
        if text.hasPrefix("<?=") { return text.dropFirst(3).startIndex }
        guard text.hasPrefix("<?"), text.prefix(5).lowercased() == "<?php" else { return nil }
        let rest = text.dropFirst(5)
        return rest.first?.isWhitespace == false ? nil : rest.startIndex
    }

    private static func isMember(_ context: Context) -> Bool {
        let previous = context.previousText
        return previous == "->" || previous == "?->" || previous == "::"
    }

    private static func kind(_ context: Context, word: Substring, fallback: SyntaxTokenKind) -> SyntaxTokenKind {
        let name = word.lowercased()
        let previous = context.previousText
        let following = context.source[word.endIndex...].drop(while: \.isWhitespace)
        let isCall = following.first == "("

        if isMember(context) {
            if previous == "::" && name == "class" && !isCall { return .keyword }
            return isCall ? .function : .property
        }

        // A qualified name can contain reserved words, even as its final component.
        if previous == "\\" || (context.source[word.endIndex...].first == "\\" && name != "namespace") {
            if isCall { return isConstructor(context) ? .className : .function }
            return word.first?.isUppercase == true || following.hasPrefix("::") ? .className : .identifier
        }

        if following.first == ":", !following.hasPrefix("::"),
           let before = context.source[..<word.startIndex].last(where: { !$0.isWhitespace }),
           before == "(" || before == "," {
            return .property
        }

        switch context.declarationKeyword {
        case "function": return .function
        case "yield" where name == "from": return .keyword
        case "case" where following.first == ";" || (following.first == "=" && !following.hasPrefix("==")): return .property
        default: break
        }

        if previous == "&", isCall, context.beforePrevious?.kind == .keyword, context.beforePreviousText.lowercased() == "function" {
            return .function
        }

        if name == "get" || name == "set", isPropertyHook(context, name: name, following: following) {
            return .keyword
        }

        if builtinConstants.contains(word) { return .builtin }
        if fallback == .identifier && following.hasPrefix("::") { return .className }

        // The dot concatenates strings. Only the member operators above access properties.
        return fallback == .property ? .identifier : fallback
    }

    private static func isPropertyHook(_ context: Context, name: String, following: Substring) -> Bool {
        let before = context.source[..<context.index].last(where: { !$0.isWhitespace })
        guard context.declarationKeyword == "final" || ["{", "}", ";", "&"].contains(before) else { return false }

        var body = following
        if name == "set", body.first == "(" {
            // A setter can declare its parameter type. A normal call to set()
            // won't have a block or expression body after the closing parenthesis.
            body = body.dropFirst().drop { !"();{}".contains($0) }
            guard body.first == ")" else { return false }
            body = body.dropFirst().drop(while: \.isWhitespace)
        }

        return body.first == "{" || body.hasPrefix("=>")
    }

    private static func isConstructor(_ context: Context) -> Bool {
        let prefix = context.source[..<context.index].reversed()
            .drop { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "\\" }
            .drop(while: \.isWhitespace)
        return String(prefix.prefix(while: \.isLetter).reversed()).lowercased() == "new"
    }
}
