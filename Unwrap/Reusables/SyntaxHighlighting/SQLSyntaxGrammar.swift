//
//  SQLSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct SQLSyntaxGrammar: SyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context
    private static let blockComment = GenericNativeScanner.BlockComment("/*", "*/", allowsNesting: true)

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .sql,
            keywords: [
                "add", "after", "all", "alter", "analyze", "and", "any", "array", "as", "asc", "auto_increment",
                "autoincrement", "before", "begin", "between", "by", "cascade", "case", "check", "collate",
                "column", "commit", "conflict", "constraint", "create", "cross", "current", "database", "declare",
                "default", "delete", "desc", "distinct", "do", "drop", "each", "else", "end", "escape", "except",
                "exists", "explain", "fetch", "filter", "first", "following", "for", "foreign", "from", "full",
                "function", "generated", "grant", "group", "groups", "having", "identity", "if", "ignore", "ilike",
                "in", "index", "inner", "insert", "intersect", "into", "is", "join", "key", "language", "last",
                "lateral", "left", "like", "limit", "matched", "materialized", "merge", "natural", "next", "no",
                "not", "nothing", "null", "nulls", "of", "offset", "on", "only", "or", "order", "outer", "over",
                "partition", "preceding", "primary", "procedure", "qualify", "range", "recursive", "references",
                "regexp", "rename", "replace", "restrict", "return", "returning", "returns", "revoke", "right",
                "rollback", "row", "rows", "savepoint", "schema", "select", "set", "some", "start", "table",
                "temp", "temporary", "then", "to", "top", "transaction", "trigger", "truncate", "unbounded",
                "union", "unique", "update", "using", "values", "view", "when", "where", "window", "with", "without", "zone"
            ],
            builtins: [
                "bigint", "bigserial", "binary", "bit", "blob", "bool", "boolean", "bytea", "char", "character",
                "clob", "current_date", "current_time", "current_timestamp", "current_user", "date", "datetime",
                "decimal", "double", "float", "int", "integer", "interval", "json", "jsonb", "nchar", "numeric",
                "nvarchar", "precision", "real", "serial", "smallint", "text", "time", "timestamp", "timestamptz",
                "tinyint", "uuid", "varbinary", "varchar", "varying"
            ],
            typeDeclarationKeywords: [],
            functionDeclarationKeywords: ["function", "procedure"],
            lineCommentMarkers: ["--"],
            stringDelimiters: ["'", "B'", "b'", "X'", "x'", "N'", "n'", "U&'", "u&'", "E'", "e'"].map {
                .init($0, closing: "'", escapeCharacter: $0 == "E'" || $0 == "e'" ? "\\" : nil, allowsNewlines: true, doublesClosingDelimiter: true)
            },
            operators: [
                "<>", "<=", ">=", "<=>", "!=", "==", "||", "&&", "<<", ">>", "::", ":=", "=>", "->", "->>",
                "#>", "#>>", "#-", "@>", "<@", "@@", "@?", "?|", "?&", "~*", "!~", "!~*", "~~", "~~*", "!~~",
                "!~~*", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^="
            ],
            additionalIdentifierBodyCharacters: ["$"],
            isCaseInsensitive: true
        )
    )

    // Most built-in functions can also be unquoted column names or aliases.
    private static let builtinCalls: Set<String> = [
        "abs", "array_agg", "avg", "cast", "ceil", "ceiling", "char_length", "coalesce", "concat", "concat_ws",
        "convert", "count", "cume_dist", "date_add", "date_part", "date_trunc", "datediff", "dense_rank",
        "extract", "first_value", "floor", "format", "greatest", "group_concat", "ifnull", "json_agg",
        "json_extract", "jsonb_agg", "lag", "last_value", "lead", "least", "left", "length", "lower", "ltrim",
        "max", "min", "now", "nth_value", "ntile", "nullif", "percent_rank", "position", "power", "random",
        "rank", "replace", "right", "round", "row_number", "rtrim", "sqrt", "string_agg", "strftime",
        "substr", "substring", "sum", "trim", "unnest", "upper"
    ]

    private static let columnListKeywords: Set<String> = [
        "table", "view", "index", "references", "into", "with", "recursive", "exists"
    ]

    func tokens(in source: String) -> [SyntaxToken] {
        var arrayDepth = 0
        var tableList = false
        var enclosingLists = [Bool]()
        return Self.scanner.tokens(
            in: source,
            customToken: { context in
                switch source[context.index] {
                case "(":
                    enclosingLists.append(tableList)
                    tableList = false
                case ")":
                    tableList = enclosingLists.popLast() ?? false
                case ";":
                    enclosingLists.removeAll(keepingCapacity: true)
                    tableList = false
                default:
                    break
                }
                return Self.specialToken(context, arrayDepth: &arrayDepth, tableList: tableList)
            },
            classifyIdentifier: { context, word, kind in
                let resolved = Self.identifierKind(context, word, kind)
                if resolved == .keyword {
                    switch word.lowercased() {
                    case "from", "join", "table": tableList = true
                    case "select", "where", "group", "order", "having", "union", "limit", "returning", "set": tableList = false
                    default: break
                    }
                }
                return resolved
            }
        )
    }

    private static func identifierKind(_ context: Context, _ word: Substring, _ kind: SyntaxTokenKind) -> SyntaxTokenKind {
        let isCall = hasArgumentList(after: word, in: context)
        if context.previousText == "." {
            guard isCall, let qualifier = context.beforePrevious else { return .property }
            return columnListKeywords.contains(wordBefore(qualifier, in: context.source)) ? .property : .function
        }

        // Tables, indexes and CTEs can be followed by a parenthesized column list.
        guard isCall else { return kind }
        if let keyword = context.declarationKeyword, kind == .function || kind == .identifier {
            if columnListKeywords.contains(keyword) { return .identifier }
            if keyword == "on", let name = context.beforePrevious, wordBefore(name, in: context.source) == "index" {
                return .identifier
            }
        }

        if builtinCalls.contains(word.lowercased()) { return .builtin }
        return kind == .identifier ? .function : kind
    }

    private static func hasArgumentList(after word: Substring, in context: Context) -> Bool {
        var start = word.endIndex
        while let index = context.scanner.nextNonWhitespaceIndex(in: context.source, after: start) {
            let rest = context.source[index...]
            if rest.hasPrefix("/*") {
                start = context.scanner.endOfBlockComment(blockComment, in: context.source, from: index)
            } else if rest.hasPrefix("--") {
                start = rest.firstIndex(where: \.isNewline) ?? rest.endIndex
            } else {
                return rest.first == "("
            }
        }
        return false
    }

    private static func wordBefore(_ token: SyntaxToken, in source: String) -> String {
        let preceding = source[..<token.range.lowerBound].reversed().drop(while: \.isWhitespace)
        return String(preceding.prefix(while: \.isLetter).reversed()).lowercased()
    }

    private static func specialToken(_ context: Context, arrayDepth: inout Int, tableList: Bool) -> SyntaxToken? {
        let source = context.source
        let index = context.index
        let input = source[index...]
        let next = source.index(after: index)

        switch source[index] {
        case "/" where input.hasPrefix("/*"):
            // SQL's ordinary comments include MySQL's executable /*! ... */ form.
            return context.token(.comment, to: context.endOfBlockComment(blockComment))
        case "\"":
            return quotedName(context, opening: "\"", closing: "\"")
        case "`":
            return quotedName(context, opening: "`", closing: "`")
        case "[":
            if arrayDepth > 0 || startsArray(context) {
                arrayDepth += 1
                return nil
            }
            return quotedName(context, opening: "[", closing: "]")
        case "]":
            arrayDepth = max(0, arrayDepth - 1)
            return nil
        case ";":
            arrayDepth = 0
            return nil
        case "u", "U":
            guard input.hasPrefix("U&\"") || input.hasPrefix("u&\"") else { return nil }
            return quotedName(context, opening: String(input.prefix(3)), closing: "\"")
        case "q", "Q":
            guard source[next...].first == "'", let delimiter = input.dropFirst(2).first, !delimiter.isWhitespace else { return nil }
            let pairs: [Character: Character] = ["[": "]", "{": "}", "(": ")", "<": ">"]
            let end = context.endOfString(.init(String(input.prefix(3)), closing: "\(pairs[delimiter] ?? delimiter)'", escapeCharacter: nil, allowsNewlines: true))
            return context.token(.string, to: end)
        case "$":
            return dollarToken(context)
        case ":" where arrayDepth > 0:
            return nil
        case ":", "@":
            let start = input.hasPrefix("@@") ? source.index(after: next) : next
            let end = context.endOfWord(from: start)
            return end > start ? context.token(.variable, to: end) : nil
        case "?":
            // PostgreSQL tests for JSON keys with ?, ?| and ?&.
            guard !input.hasPrefix("?|"), !input.hasPrefix("?&") else { return nil }
            if followsOperand(context), let key = context.nextNonWhitespace(after: next), "'$:@?".contains(key) {
                return nil
            }
            let digits = source[next...].prefix { $0.isASCII && $0.isNumber }
            return context.token(.variable, to: digits.endIndex)
        case "#":
            guard !input.hasPrefix("#>"), !input.hasPrefix("#-") else { return nil }
            if followsOperand(context), context.nextNonWhitespace(after: next)?.isNumber == true {
                return context.token(.operator, to: next)
            }
            let start = input.hasPrefix("##") ? source.index(after: next) : next
            let end = context.endOfWord(from: start)
            // SQL Server temporary tables share a prefix with MySQL comments.
            if end > start, source[end...].first == "." || expectsTable(context, tableList: tableList) {
                return context.token(.identifier, to: end)
            }
            return context.token(.comment, to: input.prefix { !$0.isNewline }.endIndex)
        default:
            return nil
        }
    }

    private static func expectsTable(_ context: Context, tableList: Bool) -> Bool {
        switch context.declarationKeyword {
        case "table", "from", "join", "into", "update", "exists", "on", "insert", "delete", "merge", "using", "truncate", "references":
            return true
        default:
            // A comma in a SELECT list can still introduce a MySQL comment.
            guard tableList, let previous = context.previous else { return false }
            let gap = context.source[previous.range.upperBound..<context.index]
            return gap.last { !$0.isWhitespace } == ","
        }
    }

    private static func followsOperand(_ context: Context) -> Bool {
        guard let token = context.previous, token.kind != .keyword, token.kind != .operator else { return false }
        let gap = context.source[token.range.upperBound..<context.index]
        return gap.allSatisfy { $0.isWhitespace || $0 == ")" || $0 == "]" }
    }

    // Leave PostgreSQL array constructors and subscripts open for normal tokenization.
    private static func startsArray(_ context: Context) -> Bool {
        if context.source[context.index...].hasPrefix("[]") { return true }
        if let preceding = context.source[..<context.index].last, preceding == "]" || preceding == ")" { return true }
        guard let token = context.previous else { return false }
        if token.kind == .keyword { return context.declarationKeyword == "array" }
        return token.kind != .operator && token.range.upperBound == context.index
    }

    private static func quotedName(_ context: Context, opening: String, closing: String) -> SyntaxToken {
        let end = context.endOfString(.init(opening, closing: closing, escapeCharacter: nil, allowsNewlines: true, doublesClosingDelimiter: true))
        return context.token(context.previousText == "." ? .property : .identifier, to: end)
    }

    private static func dollarToken(_ context: Context) -> SyntaxToken? {
        let source = context.source
        let tail = source[context.index...].dropFirst()
        if tail.first?.isNumber == true {
            return context.token(.variable, to: tail.prefix(while: \.isNumber).endIndex)
        }

        // Match PostgreSQL's case-sensitive $tag$ delimiters, including the empty $$ tag.
        let tag = tail.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        if source[tag.endIndex...].first == "$" {
            let end = context.endOfString(.init("$\(tag)$", escapeCharacter: nil, allowsNewlines: true))
            return context.token(.string, to: end)
        }

        return tag.isEmpty ? nil : context.token(.variable, to: tag.endIndex)
    }
}
