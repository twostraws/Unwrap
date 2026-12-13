//
//  TypeScriptSyntaxGrammar+Groups.swift
//  Unwrap
//

nonisolated extension TypeScriptSyntaxGrammar {
    static func hasGroupedTypeOperand(
        _ context: GenericNativeScanner.Context,
        word: Substring,
        opening: String.Index
    ) -> Bool {
        switch word {
        case "as", "keyof", "satisfies":
            return true
        case "is":
            // A type predicate names its parameter (or this) before "is".
            guard let subject = context.previous, context.separator == nil else { return false }
            return context.previousText == "this" || [.identifier, .className, .builtin].contains(subject.kind)
        case "readonly":
            // An empty subscript distinguishes the array type from readonly(x)[0].
            guard let end = endOfGroup(in: context.source, from: opening, opening: "(", closing: ")") else { return false }
            let suffix = context.source[end...].drop(while: \.isWhitespace)
            return suffix.first == "[" && context.nextNonWhitespace(after: suffix.dropFirst().startIndex) == "]"
        default:
            return false
        }
    }

    static func endOfTypeArguments(in source: String, from start: String.Index) -> String.Index? {
        endOfGroup(in: source, from: start, opening: "<", closing: ">")
    }

    /// Look ahead through a possible generic call or TSX arrow signature. Bound the
    /// search so repeated unmatched opening brackets can't cause quadratic work.
    static func endOfGroup(
        in source: String,
        from start: String.Index,
        opening: Character,
        closing: Character
    ) -> String.Index? {
        guard start < source.endIndex, source[start] == opening else { return nil }

        var remaining = source[start...].prefix(1_024)
        var expected = [Character]()

        while let character = remaining.popFirst() {
            switch character {
            case opening:
                expected.append(closing)
            case closing:
                guard expected.popLast() == character else { return nil }
                if expected.isEmpty { return remaining.startIndex }
            case "(":
                expected.append(")")
            case "[":
                expected.append("]")
            case "{":
                expected.append("}")
            case ")", "]", "}":
                guard expected.popLast() == character else { return nil }
            case ";" where opening == "<" && expected.last != "}":
                // Semicolons can separate members in an object type.
                return nil
            case "=" where remaining.first == ">":
                remaining.removeFirst()
            case "&", "|":
                // A && B or A || B between comparisons isn't a type argument.
                if opening == "<", remaining.first == character { return nil }
            case "'", "\"", "`":
                while let next = remaining.popFirst(), next != character {
                    if next == "\\" { _ = remaining.popFirst() }
                }
            case "/" where remaining.first == "/":
                remaining = remaining.drop(while: { !$0.isECMAScriptLineTerminator })
            case "/" where remaining.first == "*":
                remaining.removeFirst()
                while let next = remaining.popFirst() {
                    if next == "*", remaining.first == "/" {
                        remaining.removeFirst()
                        break
                    }
                }
            default:
                break
            }
        }

        return nil
    }
}
