//
//  RustSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct RustSyntaxGrammar: SyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context
    private static let blockComment = GenericNativeScanner.BlockComment("/*", "*/", allowsNesting: true)

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .rust,
            keywords: [
                "abstract", "as", "async", "await", "become", "box", "break", "const", "continue", "crate",
                "do", "dyn", "else", "enum", "extern", "final", "fn", "for", "gen", "if", "impl", "in", "let",
                "loop", "macro", "match", "mod", "move", "mut", "override", "priv", "pub", "ref", "return",
                "self", "Self", "static", "struct", "super", "trait", "try", "type", "typeof", "unsafe",
                "unsized", "use", "virtual", "where", "while", "yield"
            ],
            builtins: [
                "bool", "char", "f32", "f64", "i8", "i16", "i32", "i64", "i128", "isize", "str",
                "u8", "u16", "u32", "u64", "u128", "usize", "Box", "Option", "Some", "None", "Result",
                "Ok", "Err", "String", "Vec", "AsRef", "AsMut", "From", "Into", "TryFrom", "TryInto",
                "Clone", "Copy", "Default", "Drop", "Eq", "Ord", "PartialEq", "PartialOrd", "Fn", "FnMut",
                "FnOnce", "Send", "Sized", "Sync", "Unpin", "ToOwned", "ToString", "Iterator", "IntoIterator",
                "FromIterator", "DoubleEndedIterator", "ExactSizeIterator", "Extend", "Future", "IntoFuture"
            ],
            typeDeclarationKeywords: ["enum", "struct", "trait", "type", "union"],
            functionDeclarationKeywords: ["fn", "macro_rules!"],
            lineCommentMarkers: ["//"],
            blockComments: [blockComment],
            stringDelimiters: [
                .init("b\"", closing: "\"", allowsNewlines: true),
                .init("c\"", closing: "\"", allowsNewlines: true),
                .init("\"", allowsNewlines: true)
            ],
            operators: [
                "<<=", ">>=", "..=", "...", "=>", "->", "::", "==", "!=", "<=", ">=", "&&", "||",
                "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<", ">>", ".."
            ],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func tokens(in source: String) -> [SyntaxToken] {
        Self.scanner.tokens(in: source, customToken: Self.specialToken, classifyIdentifier: Self.identifierKind)
    }

    private static func specialToken(_ context: Context) -> SyntaxToken? {
        let input = context.source[context.index...]
        if let end = endOfRawString(in: context.source, from: context.index) {
            return context.token(.string, to: end)
        }
        switch input.first {
        case "'",
             "b" where input.hasPrefix("b'"):
            return apostrophe(in: input, context: context)
        case "/":
            if input.hasPrefix("////") {
                return context.token(.comment, to: input.firstIndex(where: \.isNewline) ?? input.endIndex)
            }
            if input.hasPrefix("/**/") || input.hasPrefix("/***") {
                return context.token(.comment, to: context.endOfBlockComment(blockComment))
            }
            return nil
        case "#":
            let inner = input.hasPrefix("#!")
            let rest = input.dropFirst(inner ? 2 : 1).drop(while: \.isWhitespace)
            if rest.first == "[" {
                return context.token(.attribute, to: rest.dropFirst().startIndex)
            }
            if inner, context.index == context.source.startIndex {
                return context.token(.comment, to: input.firstIndex(where: \.isNewline) ?? input.endIndex)
            }
            return nil
        case "@":
            return context.token(.operator, to: input.dropFirst().startIndex)
        case "$":
            guard let name = nameStart(in: input.dropFirst()) else {
                return context.token(.operator, to: input.dropFirst().startIndex)
            }
            return context.token(.variable, to: context.endOfWord(from: name))
        default:
            return specialName(in: input, context: context)
        }
    }

    private static func endOfRawString(
        in source: String,
        from start: String.Index
    ) -> String.Index? {
        var index = start

        if source[index...].hasPrefix("br") || source[index...].hasPrefix("cr") {
            source.formIndex(&index, offsetBy: 2)
        } else if source[index] == "r" {
            source.formIndex(after: &index)
        } else {
            return nil
        }

        var hashCount = 0

        while index < source.endIndex, source[index] == "#" {
            hashCount += 1
            source.formIndex(after: &index)
        }

        guard index < source.endIndex, source[index] == "\"" else { return nil }
        source.formIndex(after: &index)

        while index < source.endIndex {
            guard source[index] == "\"" else {
                source.formIndex(after: &index)
                continue
            }

            var candidate = source.index(after: index)
            var matchedHashes = 0

            while candidate < source.endIndex,
                  matchedHashes < hashCount,
                  source[candidate] == "#" {
                matchedHashes += 1
                source.formIndex(after: &candidate)
            }

            if matchedHashes == hashCount {
                return candidate
            }

            source.formIndex(after: &index)
        }

        return source.endIndex
    }

    private static func specialName(in input: Substring, context: Context) -> SyntaxToken? {
        guard let start = nameStart(in: input) else { return nil }
        var end = context.endOfWord(from: start)
        if context.previous?.kind == .attribute, context.previousText.last == "[" {
            while input[end...].hasPrefix("::"), let next = nameStart(in: input[end...].dropFirst(2)) {
                end = context.endOfWord(from: next)
            }
            return context.token(.attribute, to: end)
        }

        let word = input[..<end]
        if input[end...].first == "!", !input[end...].hasPrefix("!=") {
            if word == "macro_rules" {
                return context.token(.keyword, to: input.index(after: end))
            }
            if word == "try" || !scanner.configuration.keywords.contains(String(word)) {
                return context.token(.function, to: input.index(after: end))
            }
        }

        // Escaping a keyword does not change the name's role in a declaration or call.
        guard start != input.startIndex else { return nil }
        let kind: SyntaxTokenKind
        if context.nextNonWhitespace(after: end) == "(" {
            kind = .function
        } else if context.previousText == "." {
            kind = .property
        } else {
            kind = input[start].isUppercase ? .className : .identifier
        }
        return context.token(identifierKind(context, word, kind), to: end)
    }

    private static func nameStart(in input: Substring) -> String.Index? {
        let name = input.hasPrefix("r#") ? input.dropFirst(2) : input
        guard let first = name.first, first.isLetter || first == "_" else { return nil }
        return name.startIndex
    }

    private static func identifierKind(_ context: Context, _ word: Substring, _ fallback: SyntaxTokenKind) -> SyntaxTokenKind {
        if let declaration = context.declarationKeyword {
            if scanner.configuration.typeDeclarationKeywords.contains(declaration) { return .className }
            if scanner.configuration.functionDeclarationKeywords.contains(declaration) { return .function }
        }
        guard fallback == .identifier || fallback == .property else { return fallback }
        let rest = context.source[word.endIndex...].drop(while: \.isWhitespace)
        if rest.hasPrefix("::<") { return .function }
        if rest.first == "!", let next = context.nextNonWhitespace(after: rest.dropFirst().startIndex), "([{".contains(next) {
            return .function
        }

        // These are weak keywords. For example, a set's union() is an ordinary method.
        if word == "union", nameStart(in: rest) != nil { return .keyword }
        guard word == "raw" || word == "safe" else { return fallback }
        let next = rest[..<context.endOfWord(from: rest.startIndex)]
        if word == "raw", context.previousText == "&", next == "mut" || next == "const" { return .keyword }
        if word == "safe", next == "fn" || next == "static" { return .keyword }
        return fallback
    }

    // A lifetime ends at its identifier. Only an immediately following quote
    // closes a character literal, so a later lifetime can never close this one.
    private static func apostrophe(in input: Substring, context: Context) -> SyntaxToken {
        let byte = input.first == "b"
        let content = input.dropFirst(byte ? 2 : 1)
        var rest = content
        if let name = nameStart(in: content) {
            rest = content[context.endOfWord(from: name)...]
            if !byte, rest.first != "'" {
                return context.token(.variable, to: rest.startIndex)
            }
        } else if content.first == "\\" {
            rest = content.dropFirst()
            if rest.hasPrefix("u{") {
                rest = rest.dropFirst(2).drop(while: { $0.isHexDigit || $0 == "_" })
                if rest.first == "}" { rest = rest.dropFirst() }
            } else if rest.first == "x" {
                rest = rest.dropFirst()
                for _ in 0..<2 where rest.first?.isHexDigit == true {
                    rest = rest.dropFirst()
                }
            } else if rest.first?.isNewline == false {
                rest = rest.dropFirst()
            }
        } else if content.first?.isNewline == false {
            rest = content.dropFirst()
        }
        if rest.first == "'" { rest = rest.dropFirst() }
        return context.token(.string, to: rest.startIndex)
    }
}
