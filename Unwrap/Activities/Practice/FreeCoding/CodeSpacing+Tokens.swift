//
//  CodeSpacing+Tokens.swift
//  Unwrap
//

import Foundation

/// Splitting code into words, literals, punctuation, and operators.
extension CodeSpacing {
    private static let operatorCharacters = Set("/=-+!*%<>&|^~?")

    /// Swift counts these as space on that side of an operator, so the minus sign in (-a) is still a prefix.
    private static let spaceBeforeOperator = Set("([{,;:")
    private static let spaceAfterOperator = Set(")]},;:")

    init(in code: String) {
        // Autocorrect turns three dots into an ellipsis, which is marked as the range operator it stands for.
        let code = code.replacing("…", with: "...")
        characters = Array(code)
        isLiteral = FreeCodingEvaluator.literalCharacters(in: code)

        var offset = 0
        var line = 0

        while offset < characters.count {
            let start = offset
            var kind = Kind.punctuation

            if isLiteral[offset] {
                kind = .literal
                offset = end(from: offset) { isLiteral[$0] }
            } else if characters[offset].isWhitespace {
                line += characters[offset].isNewline ? 1 : 0
                offset += 1
                continue
            } else if isWord(characters[offset]) {
                kind = .word
                offset = end(from: offset) { isLiteral[$0] == false && isWord(characters[$0]) }
            } else if let argumentsEnd = genericArgumentsEnd(from: offset) {
                // Array<Int> is one type, so its angle brackets aren't comparisons.
                kind = .word
                offset = argumentsEnd
            } else if let operatorEnd = operatorEnd(from: offset) {
                kind = operatorKind(from: offset, to: operatorEnd)
                offset = operatorEnd
            } else {
                offset += 1
            }

            let text = String(characters[start..<offset])
            tokens.append(Token(kind: kind, text: text, line: line))
            line += text.count { $0.isNewline }
        }
    }

    /// Names can use almost any character outside ASCII, emoji included, and backticks turn a keyword into one.
    private func isWord(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || "_$`".contains(character) || character.isASCII == false
    }

    private func end(from start: Int, while matches: (Int) -> Bool) -> Int {
        characters.indices[start...].first { matches($0) == false } ?? characters.count
    }

    /// Where the type arguments that open here end, as in the <String, Int> of Dictionary<String, Int>.
    private func genericArgumentsEnd(from start: Int) -> Int? {
        guard characters[start] == "<" else {
            return nil
        }

        // Type names start with a capital letter, which tells Array<Int> from count<limit. A function being
        // declared can have them after any name, as in func largest<T: Comparable>(…).
        let name = characters[..<start].reversed().drop(while: \.isWhitespace).prefix(while: isWord)
        let keyword = characters[..<name.endIndex.base].reversed().drop(while: \.isWhitespace).prefix(while: isWord)

        guard name.last?.isUppercase == true || String(keyword.reversed()) == "func" else {
            return nil
        }

        var depth = 0

        for offset in start..<characters.count where isLiteral[offset] == false {
            switch characters[offset] {
            case "<":
                depth += 1
            case ">" where characters[offset - 1] == "-":
                // The arrow of a function type, as in Array<() -> Void>.
                continue
            case ">":
                depth -= 1

                if depth == 0 {
                    return followsType(at: offset + 1) ? offset + 1 : nil
                }
            case "-" where offset + 1 < characters.count && characters[offset + 1] == ">":
                continue
            case "&" where offset + 1 < characters.count && characters[offset + 1] == "&":
                // Types are joined with a single &, so this is Count < limit && total > 0.
                return nil
            case let character where isWord(character) || character.isWhitespace || ",:[]()?.&".contains(character):
                continue
            default:
                return nil
            }
        }

        return nil
    }

    /// Whether what comes after a closing angle bracket can come after a type. In Count < limit, total > -1
    /// and total >= 0 it can't, so those brackets are comparisons.
    private func followsType(at offset: Int) -> Bool {
        let next = end(from: offset) { characters[$0] == " " || characters[$0] == "\t" }

        guard next < characters.count else {
            return true
        }

        return characters[offset] != "=" && "-+*/%<>^~".contains(characters[next]) == false
    }

    /// Where the operator that starts here ends, or nil when there isn't one.
    private func operatorEnd(from start: Int) -> Int? {
        let isDot = characters[start] == "."
        let isDotOperator = isDot && start + 1 < characters.count && characters[start + 1] == "."

        guard isDot || Self.operatorCharacters.contains(characters[start]) else {
            return nil
        }

        // A ! or ? with no space before it always belongs to the value on its left, so a!=b is a! = b.
        // A single dot is never part of anything longer.
        if (isDot && isDotOperator == false) || ("!?".contains(characters[start]) && hasSpace(before: start) == false) {
            return start + 1
        }

        // Only an operator that starts with a dot, such as ..., can have dots inside it.
        return end(from: start) { offset in
            isLiteral[offset] == false && (Self.operatorCharacters.contains(characters[offset]) || (isDotOperator && characters[offset] == "."))
        }
    }

    private func operatorKind(from start: Int, to end: Int) -> Kind {
        let text = String(characters[start..<end])
        let hasSpaceBefore = hasSpace(before: start)
        var hasSpaceAfter = end == characters.count || characters[end].isWhitespace || Self.spaceAfterOperator.contains(characters[end])

        // In x == .none the dot starts a new value, but in x==.none Swift takes the operator to end one.
        if end < characters.count, characters[end] == ".", isLiteral[end] == false {
            hasSpaceAfter = hasSpaceBefore == false
        }

        switch (hasSpaceBefore, hasSpaceAfter) {
        case (false, true) where text == ".":
            // A dot that touches the value before it needs a name straight after it: numbers. count is an
            // error, so that dot is an operator with nothing to work on.
            return .postfixOperator
        case _ where text == "->" || text == ".":
            // The arrow before a return type is punctuation, so it can be spaced any way. So can a dot
            // that starts a line or follows a space.
            return .punctuation
        case (false, _) where text == "!" || text == "?":
            return .postfixOperator
        case (true, _) where text == "?":
            // With a space before it, a lone question mark is always the choice in a ? b : c.
            return .infixOperator
        case (true, true), (false, false):
            return .infixOperator
        case (true, false):
            return .prefixOperator
        case (false, true):
            return .postfixOperator
        }
    }

    private func hasSpace(before offset: Int) -> Bool {
        offset == 0 || characters[offset - 1].isWhitespace || Self.spaceBeforeOperator.contains(characters[offset - 1])
    }
}
