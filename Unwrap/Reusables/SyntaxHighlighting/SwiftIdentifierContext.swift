//
//  SwiftIdentifierContext.swift
//  Unwrap
//

/// Tracks significant tokens within one Swift fragment. An interpolated expression
/// starts its own context, so its braces cannot change the surrounding statement.
nonisolated struct SwiftIdentifierContext {
    private static let reservedKeywords: Set<String> = [
        "Any", "Self", "_", "as", "associatedtype", "break", "case", "catch", "class", "continue",
        "default", "defer", "deinit", "do", "else", "enum", "extension", "fallthrough", "false", "fileprivate",
        "for", "func", "guard", "if", "import", "in", "init", "inout", "internal", "is", "let", "nil",
        "operator", "precedence", "precedencegroup", "private", "protocol", "public", "repeat", "rethrows",
        "return", "self", "static", "struct", "subscript", "super", "switch", "throw", "throws", "true",
        "try", "typealias", "unsafe", "var", "where", "while"
    ]

    private static let declarationKeywords: Set<String> = [
        "actor", "associatedtype", "class", "enum", "extension", "protocol", "struct", "typealias"
    ]

    private static let contextualKeywords: Set<String> = [
        "Protocol", "Type", "actor", "any", "associativity", "async", "await", "borrow", "borrowing",
        "consume", "consuming", "convenience", "copy", "didSet", "discard", "distributed", "dynamic",
        "each", "final", "get", "higherThan", "indirect", "infix", "initializes", "isolated", "lazy",
        "left", "lowerThan", "macro", "modify", "mutate", "mutating", "none", "nonisolated",
        "nonmutating", "nonsending", "open", "optional", "override", "package", "postfix", "prefix",
        "read", "required", "right", "safe", "scoped", "sending", "set", "some", "then", "unowned",
        "using", "weak", "willSet", "yield", "yielding"
    ]

    private var beforePrevious: Substring = ""
    private var previous: Substring = ""
    private var previousKeyword: String?
    private(set) var inCondition = false
    private var delimiters = [(inCondition: Bool, isBracket: Bool, braceDepth: Int)]()
    private var repeatBodies = [Bool]()
    private var closedRepeatBody = false

    var canStartLabel: Bool {
        // A comma starts another label only inside this argument list or
        // subscript. A nested declaration can have its own generic constraints.
        previous == "(" || previous == "[" || previous == "," && delimiters.last?.braceDepth == repeatBodies.count
    }

    var isMemberAccess: Bool {
        previous == "." || previous == "?." || previous == "!."
    }

    mutating func record(_ token: Substring, keyword: String?) {
        // A nested argument or subscript can itself contain trailing closures.
        // The condition following a repeat body has no opening brace of its own.
        let followsRepeat = closedRepeatBody
        closedRepeatBody = false
        switch token {
        case "(", "[":
            delimiters.append((inCondition, token == "[", repeatBodies.count))
            inCondition = false
        case ")", "]":
            inCondition = delimiters.popLast()?.inCondition ?? false
        case "{":
            repeatBodies.append(previousKeyword == "repeat")
            inCondition = false
        case "}":
            closedRepeatBody = repeatBodies.popLast() ?? false
            inCondition = false
        case ";":
            inCondition = false
        default:
            break
        }
        beforePrevious = previous
        previous = token
        previousKeyword = keyword
        switch keyword {
        case "while":
            inCondition = !followsRepeat
        case "if", "guard", "for", "switch", "catch":
            inCondition = true
        default:
            break
        }
    }

    func kind(for word: String, followedBy next: Character?, isCall: Bool, isLabel: Bool, trivia: Substring) -> SyntaxTokenKind {
        let startsUppercase = word.first?.isUppercase == true
        if isMemberAccess {
            if ["self", "init", "Type", "Protocol"].contains(word) { return .keyword }
            if startsUppercase { return .className }
            return isCall ? .function : .property
        }
        // Dictionary keys can look like argument labels, including after a comma.
        let isKey = delimiters.last?.isBracket == true && (startsUppercase || ["true", "false", "nil", "self"].contains(word))
        if isLabel, word != "_", !isKey {
            return .identifier
        }
        if Self.reservedKeywords.contains(word) {
            return .keyword
        }
        if previousKeyword == "func", next == "(" || next == "<" {
            return .function
        }
        let followsDeclaration = previousKeyword.map(Self.declarationKeywords.contains) ?? false
        if followsDeclaration, next == "{" || next == ":" || next == "<" {
            return .className
        }
        if Self.contextualKeywords.contains(word), !isContextualName(word, followedBy: next, trivia: trivia) {
            return .keyword
        }
        if followsDeclaration || startsUppercase {
            return .className
        }
        return isCall ? .function : .identifier
    }

    private func isContextualName(_ word: String, followedBy next: Character?, trivia: Substring) -> Bool {
        if word == "await", previousKeyword == "for" || next == "(" || next?.isLetter == true { return false }
        if word == "async", previous == ")" || previousKeyword == "get" { return false }
        if next == ":", ["associativity", "higherThan", "lowerThan"].contains(word) { return false }
        if previous == ":", beforePrevious == "associativity" { return false }
        if previous == "(", next == ")" {
            switch (beforePrevious, word) {
            case ("nonisolated", "nonsending"), ("unowned", "safe"), ("@isolated", "any"):
                return false
            default:
                break
            }
        }
        if word == "set", previous == "(", ["private", "fileprivate", "internal", "package", "public"].contains(beforePrevious) {
            return false
        }
        if isAccessor(word, followedBy: next) { return false }

        if previousKeyword == "for" { return true }
        let endsLine = trivia.contains(where: \.isSourceNewline)
        if previousKeyword == "let" || previousKeyword == "var" {
            return endsLine || next?.isLetter != true
        }
        // Await introduces an expression. Yield introduces a statement, but
        // can still name a value on the right of an assignment or in a call.
        if let next, !",:;)]}=".contains(next) {
            if word == "await" { return false }
            if word == "yield", !trivia.isEmpty, !["=", "(", ",", "return"].contains(previous) { return false }
        }
        if endsLine, previousKeyword == "return" { return true }
        if endsLine, let last = previous.last, "=+-*/%&|<>".contains(last) { return true }
        if next == "{" { return inCondition || word != "async" }
        if next == "(" { return word != "unowned" && word != "nonisolated" && word != "package" }
        guard let next else { return true }
        return ".,:;)[]}!?=+-*/%&|<>".contains(next)
    }

    private func isAccessor(_ word: String, followedBy next: Character?) -> Bool {
        guard ["get", "set", "willSet", "didSet", "borrow", "mutate"].contains(word) else { return false }
        if next == "(" {
            // get() and set(value) are ordinary calls in a function body.
            return word == "willSet" || word == "didSet" || (word == "set" && previous == "}")
        }
        return ["{", "}", "get", "mutating", "nonmutating"].contains(previous)
    }
}
