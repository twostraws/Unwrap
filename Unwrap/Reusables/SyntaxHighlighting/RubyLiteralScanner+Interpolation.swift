//
//  RubyLiteralScanner+Interpolation.swift
//  Unwrap
//

nonisolated extension RubyLiteralScanner {
    private static let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}", "<": ">"]

    mutating func literalEnd(from start: String.Index, interpolates: Bool) -> String.Index {
        scan(source[start...].dropFirst(), opener: source[start], interpolates: interpolates)
    }

    mutating func scanHeredoc(in range: Range<String.Index>, enclosingDepth: Int = 0) {
        _ = scan(source[range], opener: nil, interpolates: true, enclosingDepth: enclosingDepth)
    }

    /// Track delimiters iteratively, including those in nested Ruby expressions.
    /// Only the outer expression is recorded here. The shared highlighter
    /// re-enters this grammar to color any nested substitutions in its body.
    private mutating func scan(_ text: Substring, opener: Character?, interpolates: Bool, enclosingDepth: Int = 0) -> String.Index {
        let closer = opener.flatMap { Self.pairs[$0] } ?? opener
        var stack = [(open: opener, close: closer, interpolates: interpolates, code: false)]
        var expression: (start: String.Index, depth: Int)?
        var heredocs: ArraySlice<RubyHeredoc> = []
        var interpolationDepth = enclosingDepth
        var index = text.startIndex
        while index < text.endIndex, let current = stack.last {
            if let body = heredocs.first?.range, index >= body.lowerBound {
                heredocs.removeFirst()
                index = max(index, body.upperBound)
                continue
            }
            let start = index
            let character = text[index]
            text.formIndex(after: &index)
            if character == "\\" {
                if index < text.endIndex { text.formIndex(after: &index) }
            } else if character == current.close {
                stack.removeLast()
                if current.code, stack.last?.code == false { interpolationDepth -= 1 }
                if let outer = expression, stack.count == outer.depth {
                    // Markers inherit the literal token's scopes, but the
                    // nested expression is lexed in a fresh context.
                    interpolations.expression(outer.start..<start, depth: enclosingDepth + 1)
                    interpolations.token(.operator, start..<index)
                    expression = nil
                }
            } else if character == current.open {
                stack.append(current)
            } else if current.code {
                if Self.quotes.contains(character) {
                    stack.append((character, character, character != "'", false))
                } else if character == "#" {
                    index = text[index...].firstIndex(where: \.isNewline) ?? text.endIndex
                } else if character == "=", source[..<start].last?.isNewline == true,
                          let end = commentEnd(in: text[start...]) {
                    index = end
                } else if character == "<", text[index...].first == "<", canOpenLiteral(in: text, at: start),
                          let doc = RubyHeredoc(text[index...].dropFirst(), after: heredocs.last?.range.upperBound, enclosingDepth: interpolationDepth) {
                    index = doc.headerEnd
                    heredocs.append(doc)
                } else if character == "$", let end = RubySyntaxGrammar.specialGlobalEnd(in: text[index...]) {
                    index = end
                } else if "/%?".contains(character), canOpenLiteral(in: text, at: start) {
                    if character == "/", text[index...].first != "=" {
                        stack.append(("/", "/", true, false))
                    } else if character == "%", let inner = percentOpener(in: text[index...]) {
                        let delimiter = text[inner.index]
                        stack.append((delimiter, Self.pairs[delimiter] ?? delimiter, inner.interpolates, false))
                        index = text.index(after: inner.index)
                    } else if character == "?", index < text.endIndex, !text[index].isWhitespace {
                        index = text[index] == "\\"
                            ? characterEscapeEnd(in: text[index...].dropFirst())
                            : text.index(after: index)
                    }
                }
            } else if current.interpolates, character == "#", index < text.endIndex {
                if text[index] == "{" {
                    text.formIndex(after: &index)
                    interpolationDepth += 1
                    if expression == nil {
                        interpolations.token(.operator, start..<index)
                        expression = (index, stack.count)
                    }
                    stack.append(("{", "}", false, true))
                } else if let end = shorthandEnd(in: text[index...]) {
                    if expression == nil {
                        interpolations.token(.operator, start..<index)
                        interpolations.token(.variable, index..<end)
                    }
                    index = end
                }
            }
        }
        // A string can close on the same line as an embedded heredoc
        // marker. Its body will then be reached by the enclosing scanner.
        if opener != nil { pendingBodies.append(contentsOf: heredocs) }
        if let expression { interpolations.expression(expression.start..<index, depth: enclosingDepth + 1) }
        return index
    }

    /// A brace in a regexp, a percent literal or a character literal belongs
    /// to that value. The same punctuation can also be an arithmetic operator.
    private func canOpenLiteral(in text: Substring, at index: String.Index) -> Bool {
        let prefix = text[..<index]
        guard let prior = prefix.last(where: { !$0.isWhitespace || $0.isNewline }) else { return true }
        if prior.isNewline || "=([{,:;!&|?+*%~^<>-".contains(prior) { return true }
        guard prior.isLetter, prefix.last?.isWhitespace == true else { return false }
        return canStartArgument(text[index...], knownMethod: false)
    }

    private func shorthandEnd(in text: Substring) -> String.Index? {
        guard text.first == "@" || text.first == "$" else { return nil }
        let name = text.dropFirst(text.hasPrefix("@@") ? 2 : 1)
        if text.first == "$", let end = RubySyntaxGrammar.specialGlobalEnd(in: name) { return end }
        guard let first = name.first, first.isLetter || first == "_" || text.first == "$" && first == "0" else { return nil }
        return name.drop(while: { $0.isLetter || $0.isNumber || $0 == "_" }).startIndex
    }
}
