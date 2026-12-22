//
//  FreeCodingEvaluator+Spacing.swift
//  Unwrap
//

import Foundation

extension FreeCodingEvaluator {
    /// Whether Swift accepts where code puts its spaces and semicolons. total= 0 and
    /// for number in numbers; { don't compile, however close they are to code that does.
    func hasValidSpacing(_ code: String) -> Bool {
        CodeSpacing(in: code).isValid
    }

    /// Marks each character that is part of a string, regex, or comment, where brackets, operators,
    /// and semicolons are text rather than code.
    static func literalCharacters(in code: String) -> [Bool] {
        let literalKinds: Set<SyntaxTokenKind> = [.string, .regex, .comment, .documentationComment]
        var literals = SwiftSyntaxGrammar().tokens(in: code)
            .filter { literalKinds.contains($0.kind) }
            .map(\.range)
            .sorted { $0.lowerBound < $1.lowerBound }[...]

        return code.indices.map { index in
            while let literal = literals.first, literal.upperBound <= index {
                literals.removeFirst()
            }

            return literals.first?.contains(index) == true
        }
    }
}

/// Reads code the way Swift's own tokenizer does, where the spaces around an operator decide what it means:
/// a - b and a-b subtract, a -b negates b, and a- b is an error.
struct CodeSpacing {
    enum Kind {
        case word, literal, punctuation

        /// An operator that works on the value after it, the values on both sides, or the value before it.
        case prefixOperator, infixOperator, postfixOperator
    }

    struct Token {
        var kind: Kind
        var text: String
        var line: Int

        /// A string can run over several lines, so what follows it isn't on the line it started on.
        var endLine: Int {
            line + text.count { $0.isNewline }
        }
    }

    /// One set of brackets that code is inside, or the code outside them all.
    private struct Level {
        /// Whether statements go directly inside these brackets, so that semicolons can too.
        var holdsStatements = true

        /// The keyword these braces belong to, such as protocol or repeat.
        var owner: String?

        /// A for, if, func, or similar that hasn't reached its opening brace yet.
        var header: String?
    }

    private static let prefixOperators: Set = ["-", "+", "!", "~", "&", "...", "..<"]
    private static let infixOperators: Set = [
        "=", "+", "-", "*", "/", "%", "+=", "-=", "*=", "/=", "%=",
        "==", "!=", "<", ">", "<=", ">=", "===", "!==", "~=", "&&", "||", "??", "?", "...", "..<",
        "&", "|", "^", "<<", ">>", "&=", "|=", "^=", "<<=", ">>=",
        "&+", "&-", "&*", "&+=", "&-=", "&*=", "&<<", "&>>", "&<<=", "&>>="
    ]

    /// Keywords that come before a value and never end one, so the minus sign in return -x is a prefix.
    private static let leadingKeywords: Set = [
        "return", "if", "guard", "while", "where", "in", "else", "case", "switch", "throw",
        "let", "var", "func", "for", "struct", "class", "enum", "import", "try", "await", "as", "is"
    ]

    /// Keywords that start something whose body comes in braces, with no semicolon allowed on the way there.
    private static let headerKeywords: Set = [
        "for", "while", "repeat", "if", "guard", "switch", "func", "init", "struct", "class", "enum", "protocol", "extension"
    ]

    /// Words that can follow a finished value on the same line.
    private static let continuationKeywords: Set = ["else", "in", "where", "as", "is"]

    /// What can't come straight after a semicolon, because it carries on the statement before it.
    private static let continuations: Set = ["{", ")", "]", ",", ":", ".", "->", "else", "in", "where", "as", "is", "catch"]
    private static let accessors: Set = ["get", "set", "willSet", "didSet"]

    /// The code, and which of its characters are text in a string or a comment rather than code.
    let characters: [Character]
    let isLiteral: [Bool]
    var tokens = [Token]()

    /// Every operator is used in a way its spacing allows, and every semicolon ends a statement.
    var isValid: Bool {
        var levels = [Level()]
        var closed: Level?

        for (index, token) in tokens.enumerated() {
            let previous = index > 0 ? tokens[index - 1] : nil
            let next = index + 1 < tokens.count ? tokens[index + 1] : nil
            let level = levels[levels.count - 1]

            guard isValidOperator(token, after: previous, before: next) else {
                return false
            }

            switch (token.kind, token.text) {
            case (.punctuation, ";"):
                guard level.holdsStatements, level.header == nil, isValidSemicolon(after: previous, before: next) else {
                    return false
                }
            case (.punctuation, "{"):
                // The observers and accessors of a property aren't statements. The body of a function or a
                // loop is, even when it starts by calling something named get.
                let isAccessorBlock = next.map { Self.accessors.contains($0.text) } == true
                    && index + 2 < tokens.count && tokens[index + 2].text == "{" && level.header == nil
                levels[levels.count - 1].header = nil
                levels.append(Level(holdsStatements: isAccessorBlock == false, owner: level.header))
            case (.punctuation, "("), (.punctuation, "["):
                levels.append(Level(holdsStatements: false))
            case (.punctuation, ")"), (.punctuation, "]"), (.punctuation, "}"):
                closed = levels.count > 1 ? levels.removeLast() : nil
            case (.word, _) where level.header == nil && startsHeader(token, after: previous, before: next, in: level, closed: closed):
                levels[levels.count - 1].header = token.text
            default:
                break
            }
        }

        return true
    }

    /// Whether an operator has the values that its spacing says it works on.
    private func isValidOperator(_ token: Token, after previous: Token?, before next: Token?) -> Bool {
        let followsValue = previous.map(endsValue) == true

        switch token.kind {
        case .word, .literal, .punctuation:
            return true
        case _ where previous?.text == "func":
            // A function can be named after the operator it provides, as in static func == (lhs: …).
            return true
        case .prefixOperator:
            // a -b puts one value straight after another.
            let isSecondValue = followsValue && previous?.endLine == token.line
            return Self.prefixOperators.contains(token.text) && isSecondValue == false
        case .infixOperator:
            // The dots that let a parameter take any number of values can have a space before them: Int ...
            let isVariadic = token.text == "..." && previous?.text.first?.isUppercase == true
            let hasValues = followsValue && (next.map(endsExpression) == false || isVariadic)
            return Self.infixOperators.contains(token.text) && (hasValues || standsAlone(after: previous, before: next))
        case .postfixOperator:
            return isValidPostfixOperator(token, after: previous, before: next)
        }
    }

    /// A value can end with a name, a literal, a closing bracket, or an operator that follows it, as in name!.
    private func endsValue(_ token: Token) -> Bool {
        switch token.kind {
        case .word:
            Self.leadingKeywords.contains(token.text) == false
        case .literal, .postfixOperator:
            true
        case .punctuation:
            ")]}".contains(token.text)
        case .prefixOperator, .infixOperator:
            false
        }
    }

    /// Whether this closes off the expression before it, leaving an operator there with nothing to work on.
    private func endsExpression(_ token: Token) -> Bool {
        token.kind == .punctuation && [")", "]", "}", ",", ";", ":"].contains(token.text)
    }

    /// An operator with nothing to work on is a value itself, as in sorted(by: >) and names[...].
    private func standsAlone(after previous: Token?, before next: Token?) -> Bool {
        guard let previous, let next, previous.kind == .punctuation, endsExpression(next) else {
            return false
        }

        return ["(", "[", ",", ":"].contains(previous.text)
    }

    private func isValidPostfixOperator(_ token: Token, after previous: Token?, before next: Token?) -> Bool {
        guard let previous else {
            return false
        }

        let isOptionalMark = token.text == "!" || token.text == "?"

        // as? Int and try? load() carry on with what they work on.
        guard previous.text != "as", previous.text != "try" else {
            return isOptionalMark
        }

        // A value straight after this one, on the same line, is a second value with nothing joining them, as
        // in the 5? 1 : 0 of a choice that is missing its space.
        let nextOnLine = next.flatMap { $0.line == token.line ? $0 : nil }
        let precedesValue = nextOnLine.map { nextOnLine in
            nextOnLine.kind == .literal || (nextOnLine.kind == .word && Self.continuationKeywords.contains(nextOnLine.text) == false)
        } ?? false

        // The 1... of names[1...] is a range with only one side. An opening bracket can't follow it even on
        // the next line, where for index in 0... would be left without the rest of its range.
        let precedesBracket = next.map { $0.kind == .punctuation && ($0.text == "(" || $0.text == "[") } ?? false
        let isOneSidedRange = token.text == "..." && precedesBracket == false
        return endsValue(previous) && precedesValue == false && (isOptionalMark || isOneSidedRange)
    }

    /// Whether a keyword starts something that has to reach its opening brace before any semicolon.
    private func startsHeader(_ token: Token, after previous: Token?, before next: Token?, in level: Level, closed: Level?) -> Bool {
        // sleep(for: 1) uses for as a label, .init() is a call, and neither #if nor import struct has a body.
        let isKeyword = next?.text != ":" && previous.map { [".", "#", "import"].contains($0.text) } != true

        guard isKeyword, Self.headerKeywords.contains(token.text) else {
            return false
        }

        switch token.text {
        case "func", "init":
            // A protocol lists the methods it needs without their bodies.
            return level.owner != "protocol"
        case "while":
            // The while that ends a repeat loop has no body of its own.
            return (previous?.text == "}" && closed?.owner == "repeat") == false
        default:
            return true
        }
    }

    /// A semicolon needs a finished statement before it, and what follows can't be the rest of that statement.
    private func isValidSemicolon(after previous: Token?, before next: Token?) -> Bool {
        guard let previous else {
            return false
        }

        // return ends a statement by itself only when nothing is left for it to return.
        let endsBlock = next.map { ["}", "case", "default"].contains($0.text) } ?? true
        let endsStatement = previous.text == "return" ? endsBlock : endsValue(previous)
        let continuesStatement = next.map { Self.continuations.contains($0.text) } ?? false
        return endsStatement && continuesStatement == false
    }
}
