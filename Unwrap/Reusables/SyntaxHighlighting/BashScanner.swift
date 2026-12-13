//
//  BashScanner.swift
//  Unwrap
//

/// A shell word can mix unquoted text, quotes and substitutions without a separator.
/// Keep a stack so nested commands can introduce their own quotes and word boundaries.
nonisolated struct BashScanner {
    var input: Substring
    private var tokens = [SyntaxToken]()
    private var context = BashWordContext.command
    private var startsWord = true
    private var inQuotes = false
    private var groups = [BashGroup]()
    var arithmeticOpenings = [String.Index: Bool]()
    private var depth = 0
    var documents = [BashHereDocument]()

    private static let operators = [
        ";;&", "<<<", "<<-", "&>>", "&&", "||", "|&", ";;", ";&", ">>", "<<", ">&", "<&",
        "&>", ">|", "<>", ";", "|", "&", "<", ">"
    ]

    init(input: Substring) {
        self.input = input
    }

    mutating func scan() -> [SyntaxToken] {
        while let first = input.first {
            if inQuotes || context == .hereDocument {
                if !expansion() { literal() }
            } else if context == .casePattern, let pattern = Self.characterClass(input) {
                take(pattern, as: .identifier)
                startsWord = false
            } else if context == .casePattern, first == "(" || first == ")" || first == "|" {
                // The ')' after a pattern belongs to the case arm, even inside $(...).
                take(input.prefix(1), as: .operator)
                if first == ")" { context = .command }
                startsWord = true
            } else if let group = groups.last, input.hasPrefix(group.closing) {
                take(input.prefix(group.closing.count), as: .operator)
                context = group.context
                inQuotes = group.quoted
                depth = group.depth
                documents = group.documents
                groups.removeLast()
                startsWord = false
            } else if context == .parameter {
                parameterOperator()
            } else if context == .pattern || context == .replacement || context == .parameterDefault {
                parameterOperand()
            } else if first.isWhitespace {
                input.removeFirst()
                startsWord = true
                if first.isNewline {
                    if ![.arithmetic, .condition, .array, .caseValue, .casePattern].contains(context) { context = .command }
                    consumeDocuments()
                }
            } else if first == "#", startsWord, context != .arithmetic {
                take(input.prefix(while: { !$0.isNewline }), as: .comment)
            } else if expansion() {
                continue
            } else if first == "\\" {
                if groups.last?.closing == "`", let escape = Self.backquoteEscape(input) {
                    take(escape, as: .string)
                    continue
                }
                let escape = input.prefix(2)
                if escape.last?.isNewline != true {
                    beginArgument()
                    take(escape, as: .string)
                } else {
                    input = input[escape.endIndex...]
                }
            } else if first == "\"" || input.hasPrefix("$\"") {
                beginArgument()
                inQuotes = true
                literal(opening: first == "$" ? 2 : 1)
            } else if first == "'" || input.hasPrefix("$'") {
                beginArgument()
                take(quotedLiteral(), as: .string)
            } else if context == .arithmetic {
                arithmetic()
            } else if input.hasPrefix("(("), startsArithmetic(input) {
                openGroup("((", closing: "))", context: .arithmetic)
            } else if input.hasPrefix("<(") || input.hasPrefix(">(") {
                beginArgument()
                openGroup(input.prefix(2))
            } else if first == "(" {
                openGroup("(")
            } else if first == ")" {
                take(input.prefix(1), as: .operator)
                startsWord = true
                context = .command
            } else if let symbol = Self.operators.first(where: input.hasPrefix) {
                control(symbol)
            } else {
                word()
            }
        }
        return tokens
    }

    mutating func take(_ text: Substring, as kind: SyntaxTokenKind, expansion: Bool = false) {
        guard !text.isEmpty else { return }
        tokens.append(SyntaxToken(
            kind: kind,
            range: text.startIndex..<text.endIndex,
            scopes: ["source.bash", kind.rawValue]
        ).inInterpolation(depth: expansion && (inQuotes || context == .hereDocument || depth > 0) ? depth + 1 : depth))
        input = input[text.endIndex...]
    }

    /// Bound the nested scan to the document even if a substitution is missing its closer.
    mutating func takeDocument(_ body: Substring, expands: Bool) {
        guard expands, depth < StringInterpolations.maximumDepth else {
            take(body, as: .string)
            return
        }
        var scanner = BashScanner(input: body)
        scanner.context = .hereDocument
        scanner.depth = depth
        tokens += scanner.scan()
        input = input[body.endIndex...]
    }

    private mutating func beginArgument() {
        if startsWord && context == .command { context = .arguments }
        startsWord = false
    }

    private mutating func openGroup(_ opening: Substring, closing: String = ")", context nested: BashWordContext = .command) {
        groups.append(BashGroup(closing: closing, context: context, quoted: inQuotes, depth: depth, documents: documents))
        documents = []
        if opening.first == "$" || closing.last == "`" { depth += 1 }
        take(input.prefix(opening.count), as: .operator)
        context = nested
        startsWord = true
        inQuotes = false
    }

    private mutating func control(_ symbol: String) {
        take(input.prefix(symbol.count), as: .operator)
        startsWord = true
        if symbol == "<<" || symbol == "<<-" {
            queueDocument(stripsTabs: symbol == "<<-")
        } else if symbol == ";;" || symbol == ";&" || symbol == ";;&" {
            context = .casePattern
        } else if !symbol.contains("<") && !symbol.contains(">") {
            if context != .condition || symbol.contains(";") { context = .command }
        } else if context == .variables {
            context = .arguments
        }
    }

    private mutating func word() {
        let word = input.prefix { !$0.isWhitespace && !"()|;&<>\\`'\"$".contains($0) && !(context == .casePattern && $0 == "[") }
        if word.isEmpty {
            // A literal dollar sign not followed by an expansion.
            beginArgument()
            take(input.prefix(1), as: .string)
            return
        }

        if startsWord, context == .command || context == .variables, assignment(word) {
            startsWord = false
            return
        }

        if (context == .condition && word == "]]") || (context == .test && word == "]") {
            take(word, as: .operator)
            context = .arguments
        } else {
            let kind = startsWord
                ? context.classify(word, followedBy: input[word.endIndex...])
                : BashWordContext.literalKind(word)
            take(word, as: kind)
            if kind == .operator && word == "=~" {
                input = input.drop(while: { $0 == " " || $0 == "\t" })
                if let first = input.first, !"'\"$".contains(first) {
                    var pattern = input
                    while let next = pattern.first, !next.isWhitespace {
                        pattern = pattern.dropFirst(next == "\\" ? 2 : 1)
                    }
                    take(input[..<pattern.startIndex], as: .regex)
                }
            }
        }
        startsWord = false
    }

    private mutating func assignment(_ word: Substring) -> Bool {
        guard let first = word.first, first.isLetter || first == "_",
              let equals = word.firstIndex(of: "=") else { return false }
        let head = word[..<equals]
        let target = head.last == "+" ? head.dropLast() : head
        let name = target.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        let suffix = target[name.endIndex...]
        guard suffix.isEmpty || (suffix.first == "[" && suffix.last == "]") else { return false }

        take(name, as: .variable)
        if !suffix.isEmpty {
            let index = suffix.dropFirst().dropLast()
            take(index, as: BashWordContext.literalKind(index))
        }
        take(input[target.endIndex...equals], as: .operator)
        if input.first == "(" { openGroup("(", context: .array) }
        return true
    }

    private mutating func arithmetic() {
        if input.first == "(" {
            openGroup("(", context: .arithmetic)
        } else if input.first == "[" {
            openGroup("[", closing: "]", context: .arithmetic)
        } else if input.first?.isNumber == true {
            var suffix = input.drop(while: \.isNumber)
            if suffix.first == "#" {
                // Bash's base#digits syntax supports bases through 64.
                suffix = suffix.dropFirst().drop { $0.isLetter || $0.isNumber || $0 == "@" || $0 == "_" }
            } else if input.hasPrefix("0x") || input.hasPrefix("0X") {
                suffix = suffix.dropFirst().drop(while: \.isHexDigit)
            }
            take(input[..<suffix.startIndex], as: .number)
        } else if input.first?.isLetter == true || input.first == "_" {
            take(input.prefix { $0.isLetter || $0.isNumber || $0 == "_" }, as: .variable)
        } else {
            let symbol = GenericNativeScanner.cStyleOperators.first(where: input.hasPrefix)
            take(input.prefix(symbol?.count ?? 1), as: .operator)
        }
        startsWord = false
    }
}

private nonisolated extension BashScanner {
    /// Unlike ordinary single quotes, ANSI-C quotes allow escaped apostrophes.
    func quotedLiteral() -> Substring {
        let ansi = input.first == "$"
        let closing = ansi ? "'" : input.first
        var rest = input.dropFirst(ansi ? 2 : 1)
        while let next = rest.popFirst() {
            if next == closing { break }
            if next == "\\", ansi { rest = rest.dropFirst() }
        }
        return input[..<rest.startIndex]
    }

    /// Quotes in a here-document are ordinary text. Parameter operands, in contrast,
    /// can introduce their own quotes, even within a double-quoted word.
    mutating func literal(opening: Int = 0) {
        var rest = input.dropFirst(opening)
        while let next = rest.first {
            if startsExpansion(rest) { break }
            if !inQuotes && context != .hereDocument {
                if next == "}" || startsQuote(rest) || (context == .pattern && next == "/") { break }
            }
            if next == "\\", groups.last?.closing == "`", let escape = Self.backquoteEscape(rest) {
                rest = rest[escape.endIndex...]
                continue
            }
            rest.removeFirst()
            if next == "\"", inQuotes {
                inQuotes = false
                break
            }
            if next == "\\" { rest = rest.dropFirst() }
        }
        let text = input[..<rest.startIndex]
        if context == .parameterDefault, groups.last?.context == .arithmetic, !inQuotes, text.allSatisfy(\.isNumber) {
            take(text, as: .number)
        } else {
            take(text, as: .string)
        }
    }

    func startsExpansion(_ text: Substring) -> Bool {
        if text.first == "`" { return true }
        if groups.last?.closing == "`", text.hasPrefix("\\`") { return true }
        guard text.first == "$", let next = Self.skippingContinuations(text.dropFirst()).first, next.isASCII else { return false }
        return next.isLetter || next.isNumber || "_({[@*#?-$!".contains(next)
    }

    mutating func expansion() -> Bool {
        guard startsExpansion(input) else { return false }
        beginArgument()
        if input.first != "$" {
            let delimiter = input.first == "`" ? "`" : "\\`"
            openGroup(delimiter[...], closing: delimiter)
            return true
        }
        let tail = Self.skippingContinuations(input.dropFirst())
        let opening = input[...tail.startIndex]
        if tail.hasPrefix("(("), startsArithmetic(tail) {
            openGroup(input[..<tail.dropFirst(2).startIndex], closing: "))", context: .arithmetic)
        } else if tail.first == "[" {
            openGroup(opening, closing: "]", context: .arithmetic)
        } else if tail.first == "(" {
            openGroup(opening)
        } else if tail.first == "{" {
            bracedParameter(opening: opening)
        } else if tail.first?.isLetter == true || tail.first == "_" {
            let name = Self.parameterName(tail)
            take(input[..<name.endIndex], as: .variable, expansion: true)
        } else {
            // Unbraced positional parameters always consume exactly one digit.
            take(opening, as: .variable, expansion: true)
        }
        return true
    }

    /// Keep simple references such as ${10} intact, and expose the operands of
    /// longer forms such as ${files[i + 1]:-$(pwd)} to the normal scanner.
    mutating func bracedParameter(opening: Substring) {
        let body = input[opening.endIndex...]
        // Bash also supports a command list in the current shell: ${ cmd; } or ${| cmd; }.
        if let first = body.first, first.isWhitespace || first == "|" {
            openGroup(first == "|" ? input[...body.startIndex] : opening, closing: "}")
            return
        }
        let hasPrefix = (body.first == "#" || body.first == "!") && body.dropFirst().first != "}"
        let tail = hasPrefix ? body.dropFirst() : body
        let name: Substring
        if tail.first?.isNumber == true {
            name = tail.prefix(while: \.isNumber)
        } else if let first = tail.first, "@*#?-$!".contains(first) {
            name = tail.prefix(1)
        } else {
            name = Self.parameterName(tail)
        }
        if !hasPrefix, !name.isEmpty, tail[name.endIndex...].first == "}" {
            take(input[...name.endIndex], as: .variable, expansion: true)
            return
        }
        openGroup(opening, closing: "}", context: .parameter)
        if hasPrefix { take(input.prefix(1), as: .operator) }
        take(name, as: .variable)
    }

    mutating func parameterOperator() {
        if input.first == "[" {
            openGroup("[", closing: "]", context: .arithmetic)
            return
        }
        let operators = [":-", ":=", ":?", ":+", "##", "%%", "//", "/#", "/%", "^^", ",,"]
        let symbol = operators.first(where: input.hasPrefix) ?? String(input.prefix(1))
        if symbol == ":" {
            context = .arithmetic
        } else if ["-", "=", "?", "+", ":-", ":=", ":?", ":+"].contains(symbol) {
            context = .parameterDefault
        } else {
            context = symbol.hasPrefix("/") ? .pattern : .replacement
        }
        take(input.prefix(symbol.count), as: .operator)
    }

    func startsQuote(_ text: Substring) -> Bool {
        if text.first == "$" { return text.hasPrefix("$'") || text.hasPrefix("$\"") }
        return text.first == "\"" || (text.first == "'" && (context != .parameterDefault || groups.last?.quoted != true))
    }

    mutating func parameterOperand() {
        if expansion() { return }
        if context == .pattern && input.first == "/" {
            take(input.prefix(1), as: .operator)
            context = .replacement
        } else if startsQuote(input) {
            if input.first == "'" || input.hasPrefix("$'") {
                take(quotedLiteral(), as: .string)
            } else {
                inQuotes = true
                literal(opening: input.first == "$" ? 2 : 1)
            }
        } else {
            literal()
        }
    }
}
