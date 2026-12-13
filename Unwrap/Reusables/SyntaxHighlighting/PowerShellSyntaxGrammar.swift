//
//  PowerShellSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct PowerShellSyntaxGrammar: InterpolatingSyntaxGrammar {
    typealias Context = GenericNativeScanner.Context
    static let blockComment = GenericNativeScanner.BlockComment("<#", "#>")
    var quoteDepth = 0

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .powershell,
            keywords: [
                "begin", "break", "catch", "class", "clean", "configuration", "continue", "data", "define",
                "do", "dynamicparam", "else", "elseif", "end", "enum", "exit", "filter", "finally", "for",
                "foreach", "from", "function", "hidden", "if", "in", "inlinescript", "parallel", "param",
                "process", "return", "sequence", "static", "switch", "throw", "trap", "try", "until", "using",
                "var", "while", "workflow"
            ],
            booleans: [],
            typeDeclarationKeywords: ["class", "enum"],
            functionDeclarationKeywords: ["configuration", "filter", "function", "workflow"],
            lineCommentMarkers: ["#"],
            blockComments: [blockComment],
            operators: [
                "--%", "??=", "??", "?.", "?[", "::", "++", "--", "&&", "||", "..",
                "+=", "-=", "*=", "/=", "%=", ">>", ">&1", ">&2"
            ],
            additionalIdentifierBodyCharacters: ["-", "#"],
            isCaseInsensitive: true,
            classifiesCallsBeforeBracesAsFunctions: true
        )
    )

    private static let builtinVariables: Set<String> = [
        "$", "?", "^", "_", "args", "consolefilename", "error", "event", "eventargs", "eventsubscriber",
        "executioncontext", "false", "foreach", "home", "host", "input", "iscoreclr", "islinux", "ismacos",
        "iswindows", "lastexitcode", "matches", "myinvocation", "nestedpromptlevel", "null", "pid", "profile",
        "psboundparameters", "pscmdlet", "pscommandpath", "psculture", "psdebugcontext", "pshome", "psitem",
        "psscriptroot", "pssenderinfo", "psuiculture", "psversiontable", "pwd", "sender", "shellid", "stacktrace",
        "switch", "this", "true",

        // Preference variables
        "confirmpreference", "debugpreference", "erroractionpreference", "errorview", "formatenumerationlimit",
        "informationpreference", "ofs", "outputencoding", "progresspreference", "psdefaultparametervalues",
        "psemailserver", "psmoduleautoloadingpreference", "psnativecommandargumentpassing",
        "psnativecommanduseerroractionpreference", "pssessionapplicationname", "pssessionconfigurationname",
        "pssessionoption", "psstyle", "verbosepreference", "warningpreference", "whatifpreference"
    ]

    private static let wordOperators: Set<String> = {
        let comparisons = [
            "contains", "eq", "ge", "gt", "in", "le", "like", "lt", "match", "ne", "notcontains",
            "notin", "notlike", "notmatch", "replace", "split"
        ]
        let other = [
            "and", "as", "band", "bnot", "bor", "bxor", "f", "is", "isnot", "join", "not", "or", "shl", "shr", "xor"
        ]
        return Set(other + comparisons.flatMap { [$0, "c" + $0, "i" + $0] })
    }()

    private static let aliases: Set<String> = [
        "cat", "cd", "cls", "copy", "del", "dir", "echo", "fc", "fl", "ft", "gc", "gci", "gcm",
        "gm", "gps", "group", "help", "irm", "iwr", "ls", "measure", "move", "pwd", "select",
        "sleep", "sort", "tee", "type", "where", "write"
    ]

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        // Look back from the end at most once per missing delimiter, even with many unfinished strings.
        lazy var lastParenthesis = source.lastIndex(of: ")") ?? source.startIndex
        lazy var lastBrace = source.lastIndex(of: "}") ?? source.startIndex
        func canClose(_ delimiter: Character, after index: String.Index) -> Bool {
            index < (delimiter == ")" ? lastParenthesis : lastBrace)
        }

        return Self.scanner.tokens(
            in: source,
            customToken: { self.specialToken($0, interpolations: interpolations, canClose: canClose) },
            classifyIdentifier: Self.identifierKind
        )
    }

    private func specialToken(
        _ context: Context, interpolations: StringInterpolations, canClose: (Character, String.Index) -> Bool
    ) -> SyntaxToken? {
        let source = context.source
        let index = context.index
        let character = source[index]
        let next = source.index(after: index)

        // Native commands can opt out of PowerShell parsing until the next pipeline or line.
        if context.previousText == "--%", character != "|",
           let previous = context.previous, !source[previous.range.upperBound..<index].contains(where: \.isNewline) {
            let end = source[index...].prefix { !$0.isNewline && $0 != "|" }.endIndex
            return context.token(.string, to: end)
        }

        if let quote = quoteDelimiter(in: source, at: index) {
            let end = endOfString(quote.delimiter, in: context, from: quote.end, interpolations: interpolations, canClose: canClose)
            return context.token(.string, to: end)
        }

        switch character {
        case "#":
            let end = context.endOfWord(from: next)
            guard source[next..<end].lowercased() == "requires", end == source.endIndex || source[end].isWhitespace else { return nil }
            return context.token(.directive, to: end)
        case "@", "$":
            if character == "@", let header = hereStringHeader(in: source, from: next) {
                let end = endOfString(
                    header.quote, in: context, from: header.end, isHereString: true,
                    interpolations: interpolations, canClose: canClose
                )
                return context.token(.string, to: end)
            }
            let variable = Self.variableOrExpression(in: source, at: index)
            return context.token(variable.kind, to: variable.end)
        case "`":
            let end = next == source.endIndex ? next : source.index(after: next)
            return context.token(.string, to: end)
        case "-", "\u{2013}", "\u{2014}", "\u{2015}":
            return Self.parameterOrOperator(context, from: next)
        case "?", "%":
            guard Self.startsCommand(context), next == source.endIndex || source[next].isWhitespace || source[next] == "{" else { return nil }
            return context.token(.function, to: next)
        case "1"..."6", "*":
            guard next < source.endIndex, source[next] == ">" else { return nil }
            var end = source.index(after: next)
            if source[end...].hasPrefix(">") {
                source.formIndex(after: &end)
            } else if source[end...].hasPrefix("&1") || source[end...].hasPrefix("&2") {
                end = source.index(end, offsetBy: 2)
            }
            return context.token(.operator, to: end)
        default:
            guard character.isLetter || character == "_" else { return nil }
            return Self.typeOrMember(context)
        }
    }

    static func variableOrExpression(
        in source: String, at index: String.Index, endsString: (String.Index) -> Bool = { _ in false }
    ) -> (kind: SyntaxTokenKind, end: String.Index) {
        let start = source.index(after: index)
        guard start < source.endIndex else { return (.operator, start) }
        let first = source[start]
        let isSplat = source[index] == "@"

        if first == "(" || isSplat && first == "{" {
            return (.operator, source.index(after: start))
        }
        if !isSplat, first == "$" || first == "^" || first == "?" {
            return (.builtin, source.index(after: start))
        }
        if !isSplat, first == "{" {
            let name = source.index(after: start)
            var end = name
            while end < source.endIndex {
                let character = source[end]
                if character == "}" {
                    let isBuiltin = builtinVariables.contains(source[name..<end].lowercased())
                    return (isBuiltin ? .builtin : .variable, source.index(after: end))
                }
                if endsString(end) { break }
                source.formIndex(after: &end)
                if character == "`", end < source.endIndex {
                    source.formIndex(after: &end)
                }
            }
            return (.variable, end)
        }

        // Provider paths can contain several colons. Only :: starts static member access.
        var end = start
        while end < source.endIndex {
            if source[end] == ":" {
                if source[end...].hasPrefix("::") { break }
            } else if !isVariableCharacter(source[end]) {
                break
            }
            source.formIndex(after: &end)
        }
        guard end > start else { return (.operator, start) }
        let isBuiltin = builtinVariables.contains(source[start..<end].lowercased())
        return (isBuiltin ? .builtin : .variable, end)
    }

    private static func isVariableCharacter(_ character: Character) -> Bool {
        if character == "_" || character == "?" { return true }
        switch character.unicodeScalars.first?.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber:
            return true
        default:
            return false
        }
    }

    private static func parameterOrOperator(_ context: Context, from start: String.Index) -> SyntaxToken? {
        let source = context.source
        guard start < source.endIndex, source[start].isLetter else { return nil }

        // Read the complete operator name. Matching a prefix would turn -InputObject into -In and putObject.
        let end = source[start...].prefix(while: \.isLetter).endIndex
        let followsCommand = context.previous?.kind == .function && followsBareWord(context)
        if !followsCommand, wordOperators.contains(source[start..<end].lowercased()) {
            return context.token(.operator, to: end)
        }
        return context.token(.attribute, to: context.endOfWord(from: end))
    }

    private static func typeOrMember(_ context: Context) -> SyntaxToken? {
        let source = context.source
        let previous = source[..<context.index].last { !$0.isWhitespace }
        if previous == "[" || previous == "," && context.previous?.kind == .className {
            let end = source[context.index...].prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." }.endIndex
            let kind: SyntaxTokenKind = context.nextNonWhitespace(after: end) == "(" ? .attribute : .className
            return context.token(kind, to: end)
        }

        if previous == "." || previous == ":", [".", "?.", "::"].contains(context.previousText) {
            let end = source[context.index...].prefix { $0.isLetter || $0.isNumber || $0 == "_" }.endIndex
            let kind: SyntaxTokenKind = context.nextNonWhitespace(after: end) == "(" ? .function : .property
            return context.token(kind, to: end)
        }
        return nil
    }

    private static func identifierKind(_ context: Context, word: Substring, defaultKind: SyntaxTokenKind) -> SyntaxTokenKind {
        if context.nextNonWhitespace(after: word.endIndex) == "=" { return .property }
        if context.previous?.kind == .keyword, context.previousText.lowercased() == "using",
           ["assembly", "module", "namespace"].contains(word.lowercased()) {
            return .keyword
        }

        // Command names are extensible. Recognize Verb-Noun names in command position, leaving bare arguments alone.
        if startsCommand(context) {
            if word.contains("-") || aliases.contains(word.lowercased()) { return .function }
        } else if defaultKind == .keyword, followsBareWord(context) {
            return .identifier
        }
        return defaultKind
    }

    private static func startsCommand(_ context: Context) -> Bool {
        guard let previous = context.previous else { return true }
        let gap = context.source[previous.range.upperBound..<context.index]
        if gap.contains(where: \.isNewline) { return true }
        if let punctuation = gap.last(where: { !$0.isWhitespace }) {
            return ";{(\\".contains(punctuation)
        }
        if previous.kind == .keyword {
            return ["return", "throw", "exit", "in"].contains(context.previousText.lowercased())
        }
        return previous.kind == .operator && ["=", "+=", "??=", "|", "&", "&&", "||", "$(", "@("].contains(context.previousText)
    }

    private static func followsBareWord(_ context: Context) -> Bool {
        guard let previous = context.previous, [.identifier, .function, .attribute].contains(previous.kind) else { return false }
        let gap = context.source[previous.range.upperBound..<context.index]
        return !gap.isEmpty && gap.allSatisfy { $0.isWhitespace && !$0.isNewline }
    }
}
