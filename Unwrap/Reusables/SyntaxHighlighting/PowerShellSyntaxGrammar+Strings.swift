//
//  PowerShellSyntaxGrammar+Strings.swift
//  Unwrap
//

nonisolated extension PowerShellSyntaxGrammar {
    private static func quoteDelimiter(_ character: Character) -> Character? {
        switch character {
        case "'", "‘", "’", "‚", "‛": "'"
        case "\"", "“", "”", "„": "\""
        default: nil
        }
    }

    // PowerShell removes one layer of double-quote escaping when it reads a subexpression
    // in a regular expandable string. Consume that layer in place to keep original token ranges.
    func quoteDelimiter(in source: String, at start: String.Index) -> (delimiter: Character, end: String.Index)? {
        guard start < source.endIndex else { return nil }
        let character = source[start]
        let delimiter = Self.quoteDelimiter(character)
        if let delimiter, delimiter == "'" || quoteDepth == 0 {
            return (delimiter, source.index(after: start))
        }
        guard delimiter == "\"" || character == "`" && quoteDepth > 0 else { return nil }

        // Each level can halve a run of repeated quotes or remove one backtick before a quote.
        var index = start
        var width = 1
        let limit = 1 << quoteDepth
        while width < limit, source[index] == "`" {
            source.formIndex(after: &index)
            guard index < source.endIndex else { return nil }
            width *= 2
        }
        guard Self.quoteDelimiter(source[index]) == "\"" else { return nil }
        source.formIndex(after: &index)
        while width < limit, index < source.endIndex, Self.quoteDelimiter(source[index]) == "\"" {
            source.formIndex(after: &index)
            width += 1
        }
        return ("\"", index)
    }

    func hereStringHeader(in source: String, from start: String.Index) -> (quote: Character, end: String.Index)? {
        guard let quote = quoteDelimiter(in: source, at: start) else { return nil }
        var index = quote.end
        while index < source.endIndex, !source[index].isNewline {
            guard source[index].isWhitespace else { return nil }
            source.formIndex(after: &index)
        }
        return (quote.delimiter, index)
    }

    private var subexpression: Self {
        Self(quoteDepth: min(quoteDepth + 1, StringInterpolations.maximumDepth))
    }

    func endOfString(
        _ quote: Character, in context: Context, from start: String.Index,
        isHereString: Bool = false, interpolations: StringInterpolations, canClose: (Character, String.Index) -> Bool
    ) -> String.Index {
        // Match nested strings and parentheses iteratively. Only record the outer string's expansions,
        // as each subexpression gets its own scan with a fresh command and variable context.
        let source = context.source
        var closers = [(delimiter: quote, isHereString: isHereString, grammar: self)]
        let expressionGrammar = isHereString ? self : subexpression
        var expressionStart: String.Index?

        // Keep valid nested strings and multiline names intact. Recover at a line-ending outer
        // quote only if there is no possible closing parenthesis or brace later in the source.
        func recoveryEnd(at position: String.Index, missing: Character) -> String.Index? {
            guard Self.quoteDelimiter(source[position]) == quote else { return nil }
            var end = source.index(after: position)
            if isHereString {
                guard source[source.index(before: position)].isNewline, end < source.endIndex, source[end] == "@" else { return nil }
                source.formIndex(after: &end)
            }
            guard end < source.endIndex, source[end].isNewline, !canClose(missing, position) else { return nil }
            return end
        }

        var index = start
        while index < source.endIndex, let closer = closers.last {
            let current = index
            let character = source[index]
            let delimiter = closer.grammar.quoteDelimiter(in: source, at: current)
            index = delimiter?.end ?? source.index(after: current)
            if character == "`", delimiter == nil, closer.delimiter != "'" {
                if index < source.endIndex { source.formIndex(after: &index) }
            } else if character == "$", closer.delimiter != "'" {
                if index < source.endIndex, source[index] == "(" {
                    source.formIndex(after: &index)
                    if closers.count == 1 {
                        interpolations.token(.operator, current..<index)
                        expressionStart = index
                    }
                    let expandsQuotes = closer.delimiter == "\"" && !closer.isHereString
                    closers.append((")", false, expandsQuotes ? closer.grammar.subexpression : closer.grammar))
                } else {
                    // A braced variable can include quotes and parentheses, even inside a subexpression.
                    let variable = Self.variableOrExpression(in: source, at: current) { position in
                        closers.count == 1 && recoveryEnd(at: position, missing: "}") != nil
                    }
                    index = variable.end
                    if closers.count == 1, variable.kind != .operator {
                        interpolations.token(variable.kind, current..<index)
                    }
                }
            } else if closer.delimiter == ")" {
                if character == ")" {
                    closers.removeLast()
                    if closers.count == 1, let opening = expressionStart {
                        interpolations.expression(opening..<current, grammar: expressionGrammar)
                        interpolations.token(.operator, current..<index)
                        expressionStart = nil
                    }
                } else if character == "(" {
                    closers.append((")", false, closer.grammar))
                } else if let delimiter {
                    if closers.count == 2, let expressionStart, let end = recoveryEnd(at: current, missing: ")") {
                        interpolations.expression(expressionStart..<current, grammar: expressionGrammar)
                        return end
                    }
                    closers.append((delimiter.delimiter, false, closer.grammar))
                } else if character == "@", let header = closer.grammar.hereStringHeader(in: source, from: index) {
                    closers.append((header.quote, true, closer.grammar))
                    index = header.end
                } else if character == "<", source[index...].hasPrefix("#") {
                    index = context.scanner.endOfBlockComment(Self.blockComment, in: source, from: current)
                } else if character == "#" {
                    index = source[index...].firstIndex(where: \.isNewline) ?? source.endIndex
                } else if context.scanner.isIdentifierStart(character) {
                    // A hash within a word belongs to the argument, as in hello#world.
                    index = context.endOfWord(from: index)
                }
            } else if let delimiter, delimiter.delimiter == closer.delimiter {
                if closer.isHereString {
                    // Quotes are literal unless they start a footer in column one.
                    if source[source.index(before: current)].isNewline, index < source.endIndex, source[index] == "@" {
                        source.formIndex(after: &index)
                        closers.removeLast()
                    }
                } else if let doubled = closer.grammar.quoteDelimiter(in: source, at: index), doubled.delimiter == closer.delimiter {
                    index = doubled.end
                } else {
                    closers.removeLast()
                }
            }
        }
        if let expressionStart {
            interpolations.expression(expressionStart..<index, grammar: expressionGrammar)
        }
        return index
    }
}
