//
//  DartStringLiteral.swift
//  Unwrap
//

/// Interpolated expressions can contain more strings, even with the same
/// delimiter. Keep the enclosing strings on a stack to avoid recursion.
nonisolated struct DartStringLiteral {
    private let delimiter: Substring
    private let isRaw: Bool
    private var braceDepth = 0

    private init?(consuming input: inout Substring) {
        isRaw = input.first == "r"
        let quoted = isRaw ? input.dropFirst() : input
        guard quoted.first == "'" || quoted.first == "\"" else { return nil }
        let triple = quoted.hasPrefix("'''") || quoted.hasPrefix("\"\"\"")
        delimiter = quoted.prefix(triple ? 3 : 1)
        input = quoted[delimiter.endIndex...]
    }

    static func end(in text: Substring, interpolations: StringInterpolations) -> String.Index? {
        var input = text
        guard var literal = Self(consuming: &input) else { return nil }
        var enclosing = [Self]()
        // Nested expressions are highlighted when their enclosing expression is scanned.
        var expressionStart: String.Index?

        while let character = input.first {
            if literal.braceDepth > 0 {
                if let nested = Self(consuming: &input) {
                    enclosing.append(literal)
                    literal = nested
                } else if character == "/", let end = DartSyntaxGrammar.endOfComment(in: input) {
                    input = input[end...]
                } else {
                    if character == "{" { literal.braceDepth += 1 }
                    if character == "}" {
                        literal.braceDepth -= 1
                        if literal.braceDepth == 0, enclosing.isEmpty, let start = expressionStart {
                            interpolations.expression(start..<input.startIndex)
                            interpolations.token(.operator, input.startIndex..<input.index(after: input.startIndex))
                            expressionStart = nil
                        }
                    }
                    input.removeFirst()
                }
            } else if input.starts(with: literal.delimiter) {
                input.removeFirst(literal.delimiter.count)
                guard let outer = enclosing.popLast() else { break }
                literal = outer
            } else if character.isSourceNewline, literal.delimiter.count == 1 {
                break
            } else if !literal.isRaw, character == "\\" {
                input.removeFirst()
                if input.first?.isSourceNewline == false { input.removeFirst() }
            } else if !literal.isRaw, character == "$" {
                let marker = input.startIndex
                input.removeFirst()
                if input.first == "{" {
                    input.removeFirst()
                    literal.braceDepth = 1
                    if enclosing.isEmpty {
                        interpolations.token(.operator, marker..<input.startIndex)
                        expressionStart = input.startIndex
                    }
                } else if enclosing.isEmpty, let first = input.first, first.isASCII, first.isLetter || first == "_" {
                    // Unlike an ordinary Dart identifier, a shorthand name stops at the next dollar.
                    let name = input.startIndex
                    input = input.drop(while: { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") })
                    interpolations.token(.operator, marker..<name)
                    interpolations.expression(name..<input.startIndex)
                }
            } else {
                input.removeFirst()
            }
        }
        if let expressionStart { interpolations.expression(expressionStart..<input.startIndex) }
        return input.startIndex
    }
}
