//
//  KotlinStringLiteral.swift
//  Unwrap
//

/// A template expression can contain lambdas, comments and further templates.
/// Track the open delimiters iteratively so deeply nested input doesn't recurse.
nonisolated enum KotlinStringLiteral {
    case text(quote: Character, raw: Bool, dollars: Int)
    case expression(closing: Character)

    static func end(in context: GenericNativeScanner.Context, interpolations: StringInterpolations) -> String.Index? {
        let source = context.source
        var input = source[context.index...]
        if input.first == "$", context.index > source.startIndex, source[source.index(before: context.index)] == "$" {
            return nil
        }
        guard let opening = consumeOpening(&input) else { return nil }
        var stack = [opening]
        var expressionStart: String.Index?

        scan: while let state = stack.last, let character = input.first {
            switch state {
            case let .text(quote, raw, dollars):
                if character == quote {
                    if raw {
                        // Extra quotes immediately before the delimiter are literal content.
                        if consumeRun("\"", in: &input) < 3 { continue }
                    } else {
                        input.removeFirst()
                    }
                    stack.removeLast()
                } else if character == "$" && quote == "\"" {
                    guard consumeRun("$", in: &input) >= dollars else { continue }
                    // Only the final required dollars introduce code. Any excess is literal.
                    let marker = source.index(input.startIndex, offsetBy: -dollars)
                    if input.first == "{" {
                        input.removeFirst()
                        if stack.count == 1 {
                            interpolations.token(.operator, marker..<input.startIndex)
                            expressionStart = input.startIndex
                        }
                        stack.append(.expression(closing: "}"))
                    } else if let reference = consumeReference(&input, in: context), stack.count == 1 {
                        interpolations.token(.operator, marker..<reference.lowerBound)
                        interpolations.expression(reference)
                    }
                } else if !raw && character.isSourceNewline {
                    break scan
                } else {
                    input.removeFirst()
                    if !raw, character == "\\", input.first?.isSourceNewline == false { input.removeFirst() }
                }
            case .expression(let closing):
                switch character {
                case "\"", "'", "$":
                    if let nested = consumeOpening(&input) { stack.append(nested) }
                case "{", "(":
                    input.removeFirst()
                    stack.append(.expression(closing: character == "{" ? "}" : ")"))
                case closing:
                    let end = input.startIndex
                    input.removeFirst()
                    stack.removeLast()
                    if stack.count == 1, let start = expressionStart {
                        interpolations.expression(start..<end)
                        interpolations.token(.operator, end..<input.startIndex)
                        expressionStart = nil
                    }
                case "`":
                    let delimiter = GenericNativeScanner.StringDelimiter("`", escapeCharacter: nil)
                    let end = context.scanner.endOfString(delimiter, in: source, from: input.startIndex)
                    input = source[end...]
                case "/" where input.hasPrefix("//"):
                    input = input.drop(while: { !$0.isSourceNewline })
                case "/" where input.hasPrefix("/*"):
                    let end = context.scanner.endOfBlockComment(KotlinSyntaxGrammar.blockComment, in: source, from: input.startIndex)
                    input = source[end...]
                case let next where next.isSourceNewline && stack.count == 2:
                    // A new declaration outside a lambda can signal an unfinished template.
                    let nextLine = input.drop(while: \.isWhitespace)
                    if case .text(_, raw: false, _) = opening, nextLine.hasPrefix("val ") || nextLine.hasPrefix("var ") {
                        break scan
                    }
                    input = nextLine
                default:
                    input.removeFirst()
                }
            }
        }
        if let start = expressionStart { interpolations.expression(start..<input.startIndex) }
        return input.startIndex
    }

    private static func consumeReference(_ input: inout Substring, in context: GenericNativeScanner.Context) -> Range<String.Index>? {
        guard let first = input.first else { return nil }
        let start = input.startIndex
        let end: String.Index
        if first == "`" {
            let delimiter = GenericNativeScanner.StringDelimiter("`", escapeCharacter: nil)
            end = context.scanner.endOfString(delimiter, in: context.source, from: start)
            guard end > input.index(after: start), input[..<end].last == "`" else { return nil }
        } else {
            guard isReferenceCharacter(first, allowsDigit: false) else { return nil }
            end = input.dropFirst().prefix { isReferenceCharacter($0, allowsDigit: true) }.endIndex
        }
        input = input[end...]
        return start..<end
    }

    // Kotlin permits letters and decimal digits, excluding letter numbers and
    // other numbers. Inspect the base scalar but keep each grapheme intact.
    private static func isReferenceCharacter(_ character: Character, allowsDigit: Bool) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter: return true
        case .decimalNumber: return allowsDigit
        default: return scalar == "_"
        }
    }

    private static func consumeOpening(_ input: inout Substring) -> Self? {
        let dollars = consumeRun("$", in: &input)
        guard let quote = input.first, quote == "\"" || (quote == "'" && dollars == 0) else { return nil }
        let raw = input.hasPrefix("\"\"\"")
        input.removeFirst(raw ? 3 : 1)
        return .text(quote: quote, raw: raw, dollars: max(1, dollars))
    }

    private static func consumeRun(_ character: Character, in input: inout Substring) -> Int {
        var count = 0
        while input.first == character {
            input.removeFirst()
            count += 1
        }
        return count
    }
}
