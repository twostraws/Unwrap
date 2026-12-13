//
//  CSSSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct CSSSyntaxGrammar: SyntaxGrammar {
    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .css,
            blockComments: GenericNativeScanner.cStyleBlockComments,
            stringDelimiters: GenericNativeScanner.cStyleStrings,
            operators: ["::", "~=", "|=", "^=", "$=", "*=", "||", "<=", ">="]
        )
    )

    func tokens(in source: String) -> [SyntaxToken] {
        let tokens = Self.scanner.tokens(in: source, customToken: Self.lexeme)
        var result = [SyntaxToken]()
        var keyframeBlocks = [Bool]()
        var start = tokens.startIndex

        // A nested "a:hover {" is a selector, even at the same depth as "color:red;".
        // Look at each statement's terminator once, after shielding strings and comments.
        for index in tokens.indices where tokens[index].kind == .plain {
            let terminator = source[tokens[index].range]
            guard terminator == "{" || terminator == "}" || terminator == ";" else { continue }
            let directive = classify(
                tokens[start..<index], in: source, opensBlock: terminator == "{",
                inKeyframes: keyframeBlocks.last == true, into: &result
            )
            if terminator == "{" {
                keyframeBlocks.append(directive == "@keyframes" || directive == "@-webkit-keyframes")
            } else if terminator == "}" {
                _ = keyframeBlocks.popLast()
            }
            start = index + 1
        }

        let tail = tokens[start...]
        let partialSelector = keyframeBlocks.isEmpty && unfinishedSelector(tail, in: source)
        _ = classify(
            tail, in: source, opensBlock: partialSelector,
            inKeyframes: keyframeBlocks.last == true, into: &result
        )
        return result
    }

    /// At end of input, an unfinished "a:hover" can look like a declaration.
    private func unfinishedSelector(_ tokens: ArraySlice<SyntaxToken>, in source: String) -> Bool {
        let prefix = tokens.drop { $0.kind == .comment || $0.kind == .documentationComment }.prefix(3)
        guard prefix.count == 3, let name = prefix.last, name.kind == .identifier else { return false }
        let colon = prefix[prefix.startIndex + 1]
        guard source[colon.range] == ":", colon.range.upperBound == name.range.lowerBound else { return false }
        return Self.pseudoClasses.contains(source[name.range].lowercased())
    }

    private func classify(
        _ tokens: ArraySlice<SyntaxToken>, in source: String, opensBlock: Bool,
        inKeyframes: Bool, into result: inout [SyntaxToken]
    ) -> String? {
        let significant = tokens.lazy.filter { $0.kind != .comment && $0.kind != .documentationComment }
        let first = significant.first
        let directive = first.flatMap { $0.kind == .directive ? source[$0.range].lowercased() : nil }
        let second = significant.dropFirst().first.map { source[$0.range] }
        let startsWithName = !opensBlock && first?.kind == .identifier
        let isDeclaration = startsWithName && second == ":"
        let isValueFragment = startsWithName && second == "("
        let isSelector = directive == "@scope" || directive == "@page"
            || directive == nil && !isDeclaration && !isValueFragment
        var groups = [(name: String, isSelector: Bool)]()
        var inAttribute = false
        var previous: Substring = ""

        for index in tokens.indices {
            let token = tokens[index]
            let text = source[token.range]
            if token.kind == .comment || token.kind == .documentationComment {
                result.append(token)
                continue
            }
            defer { previous = text }
            if token.kind == .plain {
                switch text {
                case "[": inAttribute = true
                case "]": inAttribute = false
                case "(":
                    let name = previous.lowercased()
                    groups.append((name, name == "selector" || (groups.last?.isSelector ?? isSelector)))
                case ")": _ = groups.popLast()
                default: break
                }
                continue
            }

            var range = token.range
            let kind: SyntaxTokenKind
            if groups.last?.isSelector ?? isSelector {
                if token.kind == .identifier, previous == ":" || previous == "::",
                   let prefix = result.last, prefix.range.upperBound == range.lowerBound {
                    range = prefix.range.lowerBound..<range.upperBound
                    result.removeLast()
                    kind = .selector
                } else if inKeyframes, text.lowercased() == "from" || text.lowercased() == "to" {
                    kind = .keyword
                } else if directive == "@scope", groups.isEmpty, text.lowercased() == "to" {
                    kind = .keyword
                } else if groups.last?.name.hasPrefix("nth-") == true, ["even", "odd", "of"].contains(text.lowercased()) {
                    kind = .keyword
                } else {
                    kind = selectorKind(token.kind, text: text, previous: previous, inAttribute: inAttribute)
                }
            } else if token.range == first?.range && isDeclaration {
                kind = .property
            } else if directive == "@layer", text.hasPrefix("."), let base = result.last,
                      base.kind == .identifier, base.range.upperBound == range.lowerBound {
                range = base.range.lowerBound..<range.upperBound
                result.removeLast()
                kind = .identifier
            } else if token.kind == .selector, text.hasPrefix("#") {
                let hex = text.dropFirst()
                kind = [3, 4, 6, 8].contains(hex.count) && hex.allSatisfy(\.isHexDigit) ? .number : .identifier
            } else if token.kind == .identifier {
                let next = tokens[(index + 1)...].first { $0.kind != .comment && $0.kind != .documentationComment }
                let following = next.map { source[$0.range] } ?? ""
                if following == "(", next?.range.lowerBound == range.upperBound {
                    kind = .function
                } else {
                    kind = valueKind(
                        text.lowercased(), directive: directive, group: groups.last?.name,
                        previous: previous, next: following
                    )
                }
            } else {
                kind = token.kind
            }
            result.append(kind == token.kind ? token : Self.scanner.token(kind, range))
        }
        return directive
    }

    private func selectorKind(
        _ kind: SyntaxTokenKind, text: Substring, previous: Substring, inAttribute: Bool
    ) -> SyntaxTokenKind {
        if text == "*" || text == "&" { return .selector }
        guard kind == .identifier else { return kind }
        if inAttribute {
            if previous == "[" || previous == "|" { return .attribute }
            return previous.hasSuffix("=") ? .string : .keyword
        }
        return .selector
    }

    private func valueKind(
        _ word: String, directive: String?, group: String?, previous: Substring, next: Substring
    ) -> SyntaxTokenKind {
        if directive == "@property" { return .property }
        if group == "attr" && previous == "(" { return .attribute }
        if group?.hasSuffix("-gradient") == true, ["to", "at", "from", "in"].contains(word) { return .keyword }
        if group == "color-mix" && word == "in" { return .keyword }
        if let directive {
            if ["@layer", "@keyframes", "@-webkit-keyframes"].contains(directive) { return .identifier }
            if ["and", "not", "only", "or"].contains(word) { return .keyword }
            let comparisons: [Substring] = ["=", ">", ">=", "<", "<="]
            if next == ":" || comparisons.contains(next) || comparisons.contains(previous) { return .property }
            if directive == "@media", previous == "(", next == ")" { return .property }
            if ["screen", "print", "speech"].contains(word) { return .builtin }
        }
        if word.hasPrefix("--") { return .variable }
        if word == "important" && previous == "!" { return .keyword }
        if word == "true" || word == "false" { return .boolean }
        return Self.values.contains(word) ? .builtin : .identifier
    }
}
