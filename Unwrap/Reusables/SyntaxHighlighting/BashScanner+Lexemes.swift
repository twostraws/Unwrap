//
//  BashScanner+Lexemes.swift
//  Unwrap
//

nonisolated extension BashScanner {
    /// In $((cmd) | other), the first parenthesis opens a substitution and
    /// the second a subshell. Arithmetic needs two adjacent closing parens.
    mutating func startsArithmetic(_ text: Substring) -> Bool {
        let inner = text.dropFirst().startIndex
        if let cached = arithmeticOpenings[inner] { return cached }

        var openings = [inner]
        var rest = text.dropFirst(2)
        while let character = rest.first {
            let index = rest.startIndex
            rest.removeFirst()
            switch character {
            case "\\":
                rest = rest.dropFirst()
            case "'", "\"", "`":
                while let next = rest.popFirst(), next != character {
                    if next == "\\", character != "'" { rest = rest.dropFirst() }
                }
            case "(":
                openings.append(index)
            case ")":
                guard let opening = openings.popLast() else { return false }
                let adjacent = Self.skippingContinuations(rest).first == ")"
                if openings.isEmpty { return adjacent }
                arithmeticOpenings[opening] = adjacent
            default:
                break
            }
        }
        // Keep incomplete arithmetic useful while typing. Nested candidates
        // have already been scanned to the end of the input.
        for opening in openings { arithmeticOpenings[opening] = true }
        return true
    }

    /// The shell removes backslash-newline before reading a parameter. Scan
    /// across it without changing the source offsets used for highlighting.
    static func skippingContinuations(_ text: Substring) -> Substring {
        var rest = text
        while rest.first == "\\", rest.dropFirst().first?.isNewline == true {
            rest = rest.dropFirst(2)
        }
        return rest
    }

    static func parameterName(_ text: Substring) -> Substring {
        func isNameCharacter(_ character: Character) -> Bool {
            character.isASCII && (character.isLetter || character.isNumber || character == "_")
        }
        var rest = text
        while let first = rest.first, isNameCharacter(first) {
            rest = rest.drop(while: isNameCharacter)
            let next = skippingContinuations(rest)
            guard let letter = next.first, isNameCharacter(letter) else { break }
            rest = next
        }
        return text[..<rest.startIndex]
    }

    /// Backquotes remove one layer of escaping, then the nested shell removes
    /// another. Of every four backslashes before a dollar, two or three escape it.
    static func backquoteEscape(_ text: Substring) -> Substring? {
        let slashes = text.prefix(4).prefix { $0 == "\\" }
        if slashes.count == 4 { return slashes }
        let rest = text[slashes.endIndex...]
        guard rest.first == "$" else { return nil }
        if slashes.count == 1 { return slashes }
        let literal = parameterName(rest.dropFirst())
        return text[..<literal.endIndex]
    }

    /// A bracket expression in a case pattern can match a literal ')' or '|'.
    static func characterClass(_ text: Substring) -> Substring? {
        guard text.first == "[" else { return nil }
        var rest = text.dropFirst()
        if rest.first == "!" || rest.first == "^" { rest = rest.dropFirst() }
        if rest.first == "]" { rest = rest.dropFirst() }
        while let next = rest.popFirst(), !next.isWhitespace, next != "[" {
            if next == "]" { return text[..<rest.startIndex] }
            if next == "\\" { rest = rest.dropFirst() }
        }
        return nil
    }
}
