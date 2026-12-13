//
//  CppSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct CppSyntaxGrammar: SyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .cpp,
            keywords: [
                "alignas", "alignof", "and", "and_eq", "asm", "auto", "bitand", "bitor", "bool",
                "break", "case", "catch", "char", "char8_t", "char16_t", "char32_t", "class",
                "compl", "concept", "const", "consteval", "constexpr", "constinit", "const_cast",
                "continue", "co_await", "co_return", "co_yield", "decltype", "default", "delete",
                "do", "double", "dynamic_cast", "else", "enum", "explicit", "export", "extern",
                "float", "for", "friend", "goto", "if", "inline", "int", "long", "mutable",
                "namespace", "new", "noexcept", "not", "not_eq", "nullptr", "operator", "or",
                "or_eq", "private", "protected", "public", "register", "reinterpret_cast",
                "requires", "return", "short", "signed", "sizeof", "static", "static_assert",
                "static_cast", "struct", "switch", "template", "this", "thread_local", "throw",
                "try", "typedef", "typeid", "typename", "union", "unsigned", "using", "virtual",
                "void", "volatile", "wchar_t", "while", "xor", "xor_eq"
            ],
            builtins: CFamilySyntax.builtins.union(["std", "string", "vector", "__cplusplus", "__has_cpp_attribute"]),
            typeDeclarationKeywords: ["class", "concept", "enum", "struct", "typename", "union"],
            blockComments: GenericNativeScanner.cStyleBlockComments,
            operators: CFamilySyntax.operators + ["::", ".*", "->*", "<=>"],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    // These names are common in user code too. Only color them as library names after std::.
    private static let standardNames: Set<String> = [
        "any", "array", "atomic", "bitset", "byte", "cerr", "chrono", "cin", "clog", "complex",
        "cout", "deque", "endl", "exception", "expected", "filesystem", "format_error",
        "forward_list", "function", "future", "initializer_list", "iostream", "istream", "jthread",
        "list", "lock_guard", "map", "multimap", "multiset", "mutex", "nullopt", "numbers",
        "numeric_limits", "optional", "ostream", "pair", "priority_queue", "queue", "ranges",
        "runtime_error", "set", "shared_ptr", "span", "stack", "string_view", "stringstream",
        "thread", "tuple", "unique_lock", "unique_ptr", "unordered_map", "unordered_set",
        "variant", "views", "weak_ptr", "wstring", "wstring_view"
    ]

    func tokens(in source: String) -> [SyntaxToken] {
        var attributes = CFamilyAttributes()
        var aliases = CFamilyTypedefs()
        var preprocessor = CFamilyPreprocessor()

        return Self.scanner.tokens(in: source, customToken: { context in
            attributes.observe(context)
            aliases.observe(context)
            switch source[context.index] {
            case "<" where context.previous?.kind == .keyword && context.previousText == "import":
                return CFamilySyntax.header(context)
            case "\"", "'", "u", "U", "L", "R":
                return Self.literal(context)
            default:
                return preprocessor.specialToken(context)
            }
        }, classifyIdentifier: { context, word, kind in
            if attributes.isAttribute { return .attribute }
            if let macro = preprocessor.kind(context, word) { return macro }
            if context.previousText == "using", CFamilySyntax.nextSignificantCharacter(in: source, after: word.endIndex) == "=" {
                aliases.remember(word, depth: context.braceDepth)
                return .className
            }
            return Self.identifierKind(context, word, aliases.classify(context, word, kind))
        })
    }

    private static func literal(_ context: Context) -> SyntaxToken? {
        let source = context.source
        var end: String.Index
        if let rawEnd = endOfRawString(in: source, from: context.index) {
            end = rawEnd
        } else if let delimiter = CFamilySyntax.stringDelimiters.first(where: { source[context.index...].hasPrefix($0.opening) }) {
            end = context.endOfString(delimiter)
        } else {
            return nil
        }

        // Standard string literals support s and sv. User-defined suffixes start with an underscore.
        if end < source.endIndex, source[end] == "_" || source[end] == "s", context.previousText != "operator" {
            let suffixEnd = context.endOfWord(from: end)
            let suffix = source[end..<suffixEnd]
            if suffix.first == "_" || suffix == "s" || suffix == "sv" {
                end = suffixEnd
            }
        }
        return context.token(.string, to: end)
    }

    private static func endOfRawString(
        in source: String,
        from start: String.Index
    ) -> String.Index? {
        let prefixes = ["u8R\"", "uR\"", "UR\"", "LR\"", "R\""]
        guard let prefix = prefixes.first(where: { source[start...].hasPrefix($0) }) else {
            return nil
        }

        var cursor = source.index(start, offsetBy: prefix.count)
        let delimiterStart = cursor

        while cursor < source.endIndex, source[cursor] != "(" {
            guard source[delimiterStart..<cursor].count < 16,
                  source[cursor].isWhitespace == false,
                  source[cursor] != "\\",
                  source[cursor] != ")" else {
                return nil
            }
            source.formIndex(after: &cursor)
        }

        guard cursor < source.endIndex else { return nil }
        let delimiter = String(source[delimiterStart..<cursor])
        let closing = ")\(delimiter)\""
        source.formIndex(after: &cursor)

        return source[cursor...].firstRange(of: closing)?.upperBound ?? source.endIndex
    }

    private static func identifierKind(_ context: Context, _ word: Substring, _ kind: SyntaxTokenKind) -> SyntaxTokenKind {
        guard kind != .keyword, kind != .boolean else { return kind }
        let previous = context.previousText
        let next = CFamilySyntax.nextSignificantCharacter(in: context.source, after: word.endIndex)

        if context.previous?.kind == .attribute, scanner.configuration.typeDeclarationKeywords.contains(String(context.beforePreviousText)) {
            return .className
        }
        if previous == "::", context.beforePreviousText == "std", standardNames.contains(String(word)) {
            return .builtin
        }
        if next == "(", kind == .identifier { return .function }
        if next == "<", isTemplateCall(context, after: word.endIndex) {
            return .function
        }

        // A trailing return type can use the same arrow as a pointer member.
        if previous == "->", let arrow = context.previous,
           followsParameters(context, at: arrow.range.lowerBound) || ["const", "noexcept", "mutable"].contains(context.beforePreviousText),
           kind == .builtin || kind == .className || next == "{" || context.source[word.endIndex...].hasPrefix("::") {
            return kind
        }
        if previous == "." || previous == "->" {
            return next == "(" ? .function : .property
        }

        switch word {
        case "override", "final":
            if word == "final", context.previous?.kind == .className, next == "{" || next == ":" {
                return .keyword
            }
            if followsParameters(context, at: context.index)
                || context.previous?.kind == .keyword && ["const", "volatile", "noexcept", "override", "final"].contains(previous) {
                return .keyword
            }
            if previous == "&" || previous == "&&", let qualifier = context.previous,
               followsParameters(context, at: qualifier.range.lowerBound) || context.beforePreviousText == "const" {
                return .keyword
            }
        case "module", "import":
            if context.braceDepth == 0, let next, isModuleDeclaration(context, word: word, next: next) {
                return .keyword
            }
        default:
            break
        }
        return kind
    }

    private static func followsParameters(_ context: Context, at index: String.Index) -> Bool {
        context.source[..<index].last(where: { !$0.isWhitespace }) == ")"
    }

    private static func isModuleDeclaration(_ context: Context, word: Substring, next: Character) -> Bool {
        let previous = context.source[..<context.index].last { !$0.isWhitespace || $0.isNewline }
        guard context.previous == nil || previous?.isNewline == true || previous == ";"
                || previous == "}" || context.previousText == "export" else { return false }
        return next.isLetter || next == "_" || next == ":"
            || (word == "import" ? next == "<" || next == "\"" : next == ";")
    }

    // Require an attached '<' and balanced arguments followed by '('. Bound lookahead
    // so a series of incomplete expressions cannot repeatedly scan the rest of a lesson.
    private static func isTemplateCall(_ context: Context, after name: String.Index) -> Bool {
        let source = context.source
        guard source[name] == "<" else { return false }
        var depth = 0
        var index = name
        for _ in 0..<256 {
            guard index < source.endIndex else { return false }
            let character = source[index]
            source.formIndex(after: &index)
            switch character {
            case "<":
                depth += 1
            case ">":
                depth -= 1
                if depth == 0 { return CFamilySyntax.nextSignificantCharacter(in: source, after: index) == "(" }
            case "&" where source[index...].hasPrefix("&"):
                let next = context.nextNonWhitespace(after: source.index(after: index))
                if next != ">", next != "," { return false }
            case ";", "{", "}", "=", "/", "\"", "|":
                return false
            default:
                break
            }
        }
        return false
    }
}
