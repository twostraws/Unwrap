//
//  ScalaStringScanner.swift
//  Unwrap
//

/// Interpolations can contain blocks, comments and further interpolations.
/// Track their delimiters iteratively so deeply nested input is safe.
nonisolated enum ScalaStringScanner {
    case text(multiline: Bool, interpolated: Bool)
    case expression

    static func end(
        _ context: ScalaSyntaxGrammar.Context, quote: String.Index, interpolations: StringInterpolations
    ) -> String.Index {
        let source = context.source
        var rest = source[quote...]
        var stack = [opening(&rest, interpolated: quote != context.index)]
        var expressionStart: String.Index?
        var recovery: String.Index?

        scan: while let mode = stack.last, let character = rest.first {
            switch mode {
            case let .text(multiline, interpolated):
                if character == "\"" {
                    if multiline {
                        let quotes = rest.prefix { $0 == "\"" }
                        rest = source[quotes.endIndex...]
                        if quotes.count < 3 { continue }
                    } else {
                        rest.removeFirst()
                    }
                    stack.removeLast()
                } else if interpolated, character == "$" {
                    let dollar = rest.startIndex
                    rest.removeFirst()
                    switch rest.first {
                    case "{":
                        rest.removeFirst()
                        // The grammar will scan nested strings when it
                        // highlights the enclosing expression.
                        if stack.count == 1 {
                            interpolations.token(.operator, dollar..<rest.startIndex)
                            expressionStart = rest.startIndex
                        }
                        stack.append(.expression)
                    case "$", "\"":
                        rest.removeFirst()
                    case let first? where first.isLetter || first == "_":
                        let name = rest.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                        if stack.count == 1 {
                            interpolations.token(.operator, dollar..<name.startIndex)
                            interpolations.expression(name.startIndex..<name.endIndex)
                        }
                        rest = source[name.endIndex...]
                    default:
                        break
                    }
                } else if !multiline, character == "\\" {
                    rest.removeFirst()
                    // A backslash before a dollar belongs to the literal.
                    if rest.first?.isNewline == false, !interpolated || rest.first != "$" { rest.removeFirst() }
                } else if !multiline, character.isNewline {
                    break scan
                } else {
                    rest.removeFirst()
                }
            case .expression:
                let index = rest.startIndex
                // A completed substitution may span lines. If typing stops
                // inside one, recover the next line of a single-line string.
                if character.isNewline, recovery == nil, stack.count == 2, case .text(false, _) = stack.first {
                    recovery = index
                }
                if rest.hasPrefix("/*") {
                    let end = context.scanner.endOfBlockComment(ScalaSyntaxGrammar.blockComment, in: source, from: index)
                    rest = source[end...]
                } else if rest.hasPrefix("//") {
                    rest = rest.drop { !$0.isNewline }
                } else if character == "\"" || ScalaSyntaxGrammar.isNameStart(character) {
                    let quote = ScalaSyntaxGrammar.nameEnd(context, from: index).end
                    rest = source[quote...]
                    if rest.first == "\"" {
                        let interpolated = quote != index && ScalaSyntaxGrammar.isInterpolator(source[index..<quote])
                        stack.append(opening(&rest, interpolated: interpolated))
                    }
                } else if character == "'" {
                    let token = ScalaSyntaxGrammar.apostrophe(context, at: index)
                    rest = source[token.range.upperBound...]
                } else if character == "`" {
                    let end = context.scanner.endOfString(.init("`"), in: source, from: index)
                    rest = source[end...]
                } else {
                    if character == "{" { stack.append(.expression) }
                    if character == "}" {
                        stack.removeLast()
                        if stack.count == 1, let start = expressionStart {
                            interpolations.expression(start..<index)
                            interpolations.token(.operator, index..<source.index(after: index))
                            expressionStart = nil
                            recovery = nil
                        }
                    }
                    rest.removeFirst()
                }
            }
        }

        let end = stack.count == 2 ? recovery ?? rest.startIndex : rest.startIndex
        if let expressionStart { interpolations.expression(expressionStart..<end) }
        return end
    }

    private static func opening(_ rest: inout Substring, interpolated: Bool) -> Self {
        let multiline = rest.hasPrefix("\"\"\"")
        rest.removeFirst(multiline ? 3 : 1)
        return .text(multiline: multiline, interpolated: interpolated)
    }
}
