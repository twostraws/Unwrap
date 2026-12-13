//
//  JavaSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct JavaSyntaxGrammar: SyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .java,
            keywords: [
                "abstract", "assert", "break", "case", "catch", "class", "const", "continue", "default",
                "do", "else", "enum", "extends", "final", "finally", "for", "goto", "if", "implements",
                "import", "instanceof", "interface", "native", "new", "null", "package", "private",
                "protected", "public", "return", "static", "strictfp", "super", "switch", "synchronized",
                "this", "throw", "throws", "transient", "try", "volatile", "while", "_"
            ],
            builtins: ["boolean", "byte", "char", "double", "float", "int", "long", "short", "void"],
            classNames: [
                "Boolean", "Byte", "Character", "Class", "Double", "Exception", "Float", "Integer",
                "Iterable", "List", "Long", "Map", "Object", "Optional", "RuntimeException", "Set", "Short",
                "String", "StringBuilder", "System", "Throwable"
            ],
            typeDeclarationKeywords: ["class", "enum", "interface", "@interface", "record"],
            lineCommentMarkers: ["//"],
            blockComments: GenericNativeScanner.cStyleBlockComments,
            operators: [
                ">>>=", "<<=", ">>=", "->", "::", "++", "--", "==", "!=", "<=", ">=", "&&", "||",
                "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<", ">>>", ">>", "..."
            ],
            additionalIdentifierStartCharacters: ["$"],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func tokens(in source: String) -> [SyntaxToken] {
        var syntax = JavaSyntaxContext()
        return Self.scanner.tokens(in: source, customToken: { context in
            switch source[context.index] {
            case "@":
                return Self.annotation(context)
            case "\"", "'":
                return Self.literal(context)
            case "/":
                return Self.comment(context)
            default:
                return syntax.punctuation(context)
            }
        }, classifyIdentifier: { context, word, kind in
            syntax.identifier(context, word, kind)
        })
    }

    private static func annotation(_ context: Context) -> SyntaxToken? {
        let source = context.source
        var end = context.index
        repeat {
            let start = source.index(after: end)
            guard start < source.endIndex, JavaSyntaxContext.startsName(source[start]) else { break }
            end = context.endOfWord(from: start)
        } while end < source.endIndex && source[end] == "."

        guard end > context.index else { return nil }
        let kind: SyntaxTokenKind = source[context.index..<end] == "@interface" ? .keyword : .attribute
        return context.token(kind, to: end)
    }

    private static func literal(_ context: Context) -> SyntaxToken {
        let source = context.source
        let tail = source[context.index...]
        // A text block requires a line break after the opening delimiter.
        if tail.hasPrefix("\"\"\""),
           tail.dropFirst(3).drop(while: { $0 == " " || $0 == "\t" || $0 == "\u{C}" }).first?.isNewline == true {
            return context.token(.string, to: context.endOfString(.init("\"\"\"", allowsNewlines: true)))
        }

        // A trailing backslash cannot continue a character or string literal across lines.
        let end = context.endOfString(.init(String(source[context.index])))
        return context.token(.string, to: source[context.index..<end].firstIndex(where: \.isNewline) ?? end)
    }

    private static func comment(_ context: Context) -> SyntaxToken? {
        let tail = context.source[context.index...]
        if tail.hasPrefix("//!") {
            return context.token(.comment, to: tail.firstIndex(where: \.isNewline) ?? tail.endIndex)
        }
        if tail.hasPrefix("/*!") || tail.hasPrefix("/**/") {
            return context.token(.comment, to: context.endOfBlockComment(.init("/*", "*/")))
        }
        return nil
    }
}
