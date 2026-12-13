//
//  CSharpStringLiteral.swift
//  Unwrap
//

/// C# interpolations can themselves contain any kind of literal. Keep the
/// enclosing literals on a stack so deeply nested input doesn't recurse.
nonisolated struct CSharpStringLiteral {
    private let quote: Character
    private let width: Int
    private let dollars: Int
    private let verbatim: Bool
    private var expressionStart: String.Index?
    private var formatColon: String.Index?
    private var braceDepth = 0
    private var groupDepth = 0

    private init?(consuming input: inout Substring) {
        var rest = input
        let leadingAt = rest.first == "@"
        if leadingAt { rest.removeFirst() }
        dollars = Self.consumeRun("$", in: &rest)
        verbatim = leadingAt || dollars == 1 && rest.first == "@"
        if verbatim && !leadingAt { rest.removeFirst() }

        if rest.first == "'", dollars == 0, !verbatim {
            quote = "'"
            width = 1
            rest.removeFirst()
        } else {
            guard rest.first == "\"" else { return nil }
            quote = "\""
            width = !verbatim && rest.hasPrefix("\"\"\"") ? Self.consumeRun("\"", in: &rest) : 1
            guard width > 1 || dollars <= 1 else { return nil }
            if width == 1 { rest.removeFirst() }
        }

        input = rest
    }

    static func end(in text: Substring, interpolations: StringInterpolations) -> String.Index? {
        var input = text
        guard var literal = Self(consuming: &input) else { return nil }
        var stack = [Self]()

        while !input.isEmpty {
            let start = input.startIndex
            if literal.expressionStart != nil, literal.braceDepth == 0, input.first == "}" {
                // Incomplete raw strings may have too few closing braces.
                // Keep any excess braces in the following literal text.
                _ = consumeRun("}", in: &input, limit: literal.dollars)
                if stack.isEmpty {
                    literal.recordExpression(in: text.base, to: start, interpolations: interpolations)
                    interpolations.token(.operator, start..<input.startIndex)
                }
                literal.expressionStart = nil
                literal.formatColon = nil
                literal.groupDepth = 0
            } else if literal.expressionStart == nil || literal.formatColon != nil {
                // Format text uses the enclosing string's escapes and quotes.
                guard literal.reachedEnd(&input) else { continue }
                guard let enclosing = stack.popLast() else {
                    literal.recordExpression(in: text.base, to: start, interpolations: interpolations)
                    return input.startIndex
                }
                literal = enclosing
            } else if stack.isEmpty, literal.braceDepth == 0, literal.groupDepth == 0,
                      let end = literal.recoveryEnd(in: input) {
                literal.recordExpression(in: text.base, to: start, interpolations: interpolations)
                return end
            } else if let nested = Self(consuming: &input) {
                stack.append(literal)
                literal = nested
            } else {
                literal.consumeExpression(&input)
            }
        }

        // An unfinished nested string also leaves its outer expression open.
        let outer = stack.first ?? literal
        outer.recordExpression(in: text.base, to: input.startIndex, interpolations: interpolations)
        return input.startIndex
    }

    /// An interpolation can span lines even in an ordinary string. Recover
    /// only at a statement boundary outside calls, blocks and nested literals.
    private func recoveryEnd(in input: Substring) -> String.Index? {
        guard width == 1, !verbatim else { return nil }
        if input.first?.isNewline == true {
            let line = input.dropFirst().prefix { !$0.isNewline }
            return CSharpSyntaxGrammar.beginsStatement(line) ? input.startIndex : nil
        }

        // A quote before a semicolon could start a nested string such as
        // ";". That string would need another quote on this same line.
        if input.first == "\"", input.hasPrefix("\";"),
           input.dropFirst(2).first(where: { $0 == "\"" || $0.isNewline }) != "\"" {
            return input.index(after: input.startIndex)
        }
        return nil
    }

    private func recordExpression(in source: String, to end: String.Index, interpolations: StringInterpolations) {
        guard let expressionStart else { return }
        let opening = source.index(expressionStart, offsetBy: -dollars)
        interpolations.token(.operator, opening..<expressionStart)
        interpolations.expression(expressionStart..<(formatColon ?? end))
        if let formatColon {
            let formatStart = source.index(after: formatColon)
            interpolations.token(.operator, formatColon..<formatStart)
            interpolations.token(.string, formatStart..<end)
        }
    }

    private mutating func reachedEnd(_ input: inout Substring) -> Bool {
        let character = input.first
        if character == quote {
            if width > 1 {
                guard Self.consumeRun(quote, in: &input) >= width else { return false }
            } else {
                input.removeFirst()
                if verbatim, input.first == quote {
                    input.removeFirst()
                    return false
                }
            }

            if quote == "\"", dollars == 0, input.hasPrefix("u8") || input.hasPrefix("U8") {
                let tail = input.dropFirst(2)
                if let next = tail.first, next.isLetter || next.isNumber || next == "_" { return true }
                input = tail
            }
            return true
        }

        if dollars > 0, formatColon == nil, character == "{" {
            // A doubled brace escapes a regular interpolation. In raw
            // strings the number of dollars determines the brace width.
            let count = Self.consumeRun("{", in: &input)
            if width == 1 ? !count.isMultiple(of: 2) : count >= dollars {
                expressionStart = input.startIndex
            }
        } else if width == 1, !verbatim, character == "\\" {
            input.removeFirst()
            if input.first?.isNewline == false { input.removeFirst() }
        } else if width == 1, !verbatim, character?.isNewline == true {
            return true
        } else {
            input.removeFirst()
        }
        return false
    }

    private mutating func consumeExpression(_ input: inout Substring) {
        if input.hasPrefix("//") {
            input = input.drop(while: { !$0.isNewline })
        } else if input.hasPrefix("/*") {
            input.removeFirst(2)
            while !input.isEmpty, !input.hasPrefix("*/") { input.removeFirst() }
            input = input.dropFirst(2)
        } else {
            let start = input.startIndex
            switch input.removeFirst() {
            case "{": braceDepth += 1
            case "}": braceDepth -= 1
            case "(", "[": groupDepth += 1
            case ")", "]": groupDepth = max(0, groupDepth - 1)
            case ":" where braceDepth == 0 && groupDepth == 0:
                // Commas introduce alignment expressions. Only a top-level
                // colon changes the remaining text into a format string.
                formatColon = start
            case "$": _ = Self.consumeRun("$", in: &input)
            default: break
            }
        }
    }

    private static func consumeRun(_ character: Character, in input: inout Substring, limit: Int = .max) -> Int {
        var count = 0
        while count < limit, input.first == character {
            input.removeFirst()
            count += 1
        }
        return count
    }
}
