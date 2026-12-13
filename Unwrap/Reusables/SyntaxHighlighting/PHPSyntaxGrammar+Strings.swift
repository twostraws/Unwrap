//
//  PHPSyntaxGrammar+Strings.swift
//  Unwrap
//

extension PHPSyntaxGrammar {
    static func stringLiteral(_ context: Context, interpolations: StringInterpolations, lastBrace: String.Index) -> SyntaxToken? {
        let text = context.source[context.index...]
        var rest = text.first == "b" || text.first == "B" ? text.dropFirst() : text
        var stack = [PHPStringDelimiter]()

        if let heredoc = PHPStringDelimiter.heredoc(in: &rest) {
            stack.append(heredoc)
        } else if let quote = rest.first, quote == "\"" || (quote == "`" && rest.startIndex == text.startIndex) {
            stack.append(.quote(quote))
            rest = rest.dropFirst()
        } else {
            return nil
        }

        // Only record the outermost expressions. The PHP scanner will revisit
        // their contents, including any interpolations in nested literals.
        var expressionStart: String.Index?
        while let character = rest.first, let delimiter = stack.last {
            let next = rest.dropFirst()
            switch delimiter {
            case .expression:
                if character == "}" {
                    stack.removeLast()
                    if stack.count == 1, let start = expressionStart {
                        interpolations.expression(start..<rest.startIndex)
                        interpolations.token(.operator, rest.startIndex..<next.startIndex)
                        expressionStart = nil
                    }
                    rest = next
                } else if rest.startIndex > lastBrace, stack.count == 2, case .quote(let outer) = stack.first,
                          character == outer, next.first == ";", let start = expressionStart {
                    // A quote followed by a semicolon can open a nested string.
                    // Only end the statement here if the substitution cannot close.
                    interpolations.expression(start..<rest.startIndex)
                    return context.token(.string, to: next.startIndex)
                } else {
                    consumeExpressionToken(&rest, context: context, stack: &stack)
                }
                continue
            case .quote(let quote):
                if character == quote {
                    stack.removeLast()
                    rest = next
                    continue
                }
            case .heredoc(let label, let isNowdoc):
                // Indentation and punctuation after the label are legal, but
                // a longer identifier beginning with the label is content.
                if character.isNewline {
                    let line = next.drop { $0 == " " || $0 == "\t" }
                    if let candidate = identifier(in: line), candidate.utf8.elementsEqual(label.utf8) {
                        stack.removeLast()
                        rest = line[candidate.endIndex...]
                        continue
                    }
                }
                if isNowdoc {
                    rest = next.drop { !$0.isNewline }
                    continue
                }
            }

            if character == "\\" {
                // A backslash before a newline cannot hide a heredoc terminator.
                rest = next.first?.isNewline == true ? next : next.dropFirst()
            } else if rest.hasPrefix("{$") || rest.hasPrefix("${") {
                let opening = rest.startIndex
                rest = character == "$" ? next.dropFirst() : next
                if stack.count == 1 {
                    interpolations.token(.operator, opening..<rest.startIndex)
                    if character == "$", let name = legacyVariable(in: rest) {
                        interpolations.token(variableKind(name), name.startIndex..<name.endIndex)
                        rest = rest[name.endIndex...]
                    }
                    expressionStart = rest.startIndex
                }
                stack.append(.expression)
            } else if character == "$", stack.count == 1, let name = identifier(in: next) {
                interpolations.token(variableKind(name), rest.startIndex..<name.endIndex)
                rest = next[name.endIndex...]
                consumeAccessor(&rest, context: context, interpolations: interpolations)
            } else {
                rest = next
            }
        }

        if let expressionStart {
            interpolations.expression(expressionStart..<rest.startIndex)
        }
        return context.token(.string, to: rest.startIndex)
    }

    private static func consumeExpressionToken(_ text: inout Substring, context: Context, stack: inout [PHPStringDelimiter]) {
        if text.first == "'" {
            let end = context.scanner.endOfString(.init("'", allowsNewlines: true), in: context.source, from: text.startIndex)
            text = text[end...]
        } else if text.hasPrefix("/*") {
            let end = context.scanner.endOfBlockComment(.init("/*", "*/"), in: context.source, from: text.startIndex)
            text = text[end...]
        } else if text.hasPrefix("//") || (text.first == "#" && !text.hasPrefix("#[")) {
            text = text.drop { !$0.isNewline }
        } else if let heredoc = PHPStringDelimiter.heredoc(in: &text) {
            stack.append(heredoc)
        } else if let character = text.first {
            if character == "{" {
                stack.append(.expression)
            } else if character == "\"" || character == "`" {
                stack.append(.quote(character))
            }
            text = text.dropFirst()
        }
    }

    // In legacy ${name} and ${name[index]} syntax, the first name is a
    // variable even if it spells a keyword. Other forms contain ordinary PHP.
    private static func legacyVariable(in text: Substring) -> Substring? {
        guard let name = identifier(in: text) else { return nil }
        let next = text[name.endIndex...].first
        return next == "}" || next == "[" ? name : nil
    }

    // Without braces PHP consumes at most one property or one array offset.
    // A bare key is a name here, even if it looks like a constant or keyword.
    private static func consumeAccessor(_ text: inout Substring, context: Context, interpolations: StringInterpolations) {
        if text.hasPrefix("->") || text.hasPrefix("?->") {
            let afterArrow = text.dropFirst(text.first == "?" ? 3 : 2)
            guard let property = identifier(in: afterArrow) else { return }
            interpolations.token(.operator, text.startIndex..<property.startIndex)
            interpolations.token(.property, property.startIndex..<property.endIndex)
            text = text[property.endIndex...]
            return
        }

        guard text.first == "[" else { return }
        let key = text.dropFirst()
        let kind: SyntaxTokenKind
        let end: String.Index
        if let name = identifier(in: key) {
            kind = .identifier
            end = name.endIndex
        } else if key.first == "$", let name = identifier(in: key.dropFirst()) {
            kind = variableKind(name)
            end = name.endIndex
        } else {
            let digits = key.first == "-" ? key.dropFirst() : key
            guard let first = digits.first, first.isASCII && first.isNumber else { return }
            kind = .number
            end = context.endOfNumber(from: digits.startIndex)
        }

        let closing = text[end...]
        guard closing.first == "]" || closing.isEmpty else { return }
        interpolations.token(.operator, text.startIndex..<key.startIndex)
        if key.first == "-" {
            let number = key.dropFirst().startIndex
            interpolations.token(.operator, key.startIndex..<number)
            interpolations.token(kind, number..<end)
        } else {
            interpolations.token(kind, key.startIndex..<end)
        }
        text = closing.dropFirst()
        interpolations.token(.operator, end..<text.startIndex)
    }
}
