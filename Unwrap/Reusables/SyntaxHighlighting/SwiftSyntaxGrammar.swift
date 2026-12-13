//
//  SwiftSyntaxGrammar.swift
//  Unwrap
//

import Foundation

// Keeping the Swift lexer's state transitions together makes malformed-input recovery auditable.
// swiftlint:disable file_length
/// A source-preserving lexer for modern Swift, including Swift 6.4 syntax.
///
/// This deliberately works with incomplete fragments because lesson and practice code is not
/// necessarily a complete declaration. It follows maximal-munch rules for literals and operators,
/// then adds lightweight contextual classification for types, calls, members, and SwiftUI code.
nonisolated struct SwiftSyntaxGrammar: SyntaxGrammar { // swiftlint:disable:this type_body_length
    private static let operatorCharacters: Set<Character> = [
        "/", "=", "-", "+", "!", "*", "%", "<", ">", "&", "|", "^", "?", "~", "."
    ]

    private static let regexPrefixKeywords: Set<String> = [
        "as", "await", "case", "catch", "guard", "if", "in", "is", "return", "switch", "throw",
        "try", "where", "while", "yield"
    ]

    func tokens(in source: String) -> [SyntaxToken] {
        var tokens = [SyntaxToken]()
        scan(
            source,
            range: source.startIndex..<source.endIndex,
            inheritedScopes: ["source.swift"],
            into: &tokens
        )
        return tokens
    }

    private func scan(
        _ source: String,
        range: Range<String.Index>,
        inheritedScopes: [String],
        into tokens: inout [SyntaxToken]
    ) {
        var index = range.lowerBound
        var context = SwiftIdentifierContext()
        var braceEnds = [String.Index: String.Index]()
        var regexScanner = SwiftRegexScanner()

        while index < range.upperBound {
            let start = index
            if source[index].isWhitespace {
                source.formIndex(after: &index)
                continue
            }

            if source[index...].hasPrefix("//") {
                appendLineComment(
                    in: source,
                    startingAt: &index,
                    limit: range.upperBound,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                continue
            } else if source[index...].hasPrefix("/*") {
                appendBlockComment(
                    in: source,
                    startingAt: &index,
                    limit: range.upperBound,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                continue
            }

            var keyword: String?
            if let regexEnd = regexLiteralEnd(in: source, startingAt: index, limit: range.upperBound, scanner: &regexScanner) {
                append(
                    .regex,
                    range: index..<regexEnd,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = regexEnd
            } else if stringOpening(in: source, at: index, limit: range.upperBound) != nil {
                appendString(
                    in: source,
                    startingAt: &index,
                    limit: range.upperBound,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
            } else if let end = prefixedIdentifierEnd(
                in: source,
                startingAt: index,
                prefix: "@",
                limit: range.upperBound
            ) {
                append(
                    .attribute,
                    range: index..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
            } else if source[index] == "#" {
                // The entire run has already failed both raw literal checks.
                // Only its last hash can still introduce a directive or macro.
                index = source[index..<range.upperBound].prefix { $0 == "#" }.endIndex
                if index < range.upperBound, isIdentifierHead(source[index]) {
                    let directive = source.index(before: index)
                    index = identifierEnd(in: source, startingAt: index, limit: range.upperBound)
                    append(.directive, range: directive..<index, inheritedScopes: inheritedScopes, into: &tokens)
                }
            } else if let end = keyPathComponentEnd(in: source, startingAt: index, limit: range.upperBound) {
                append(
                    .property,
                    range: index..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
            } else if let end = dollarIdentifierEnd(in: source, startingAt: index, limit: range.upperBound) {
                append(
                    .variable,
                    range: index..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
            } else if isDigit(source[index], radix: 10) {
                let end = numberEnd(in: source, startingAt: index, limit: range.upperBound, isTupleIndex: context.isMemberAccess)
                append(
                    .number,
                    range: index..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
            } else if source[index] == "`" {
                let end = backtickedIdentifierEnd(in: source, startingAt: index, limit: range.upperBound)
                append(
                    .identifier,
                    range: index..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
            } else if isIdentifierHead(source[index]) {
                let end = identifierEnd(in: source, startingAt: index, limit: range.upperBound)
                let word = String(source[index..<end])
                let next = nextSignificantIndex(in: source, from: end, limit: range.upperBound)
                let following = source[next..<range.upperBound]
                let endsLine = source[end..<next].contains(where: \.isSourceNewline)
                let isCall = (following.first == "(" && !endsLine)
                    || (next == end && (following.hasPrefix("?(") || following.hasPrefix("!(")))
                    || (following.first == "{" && (!context.inCondition || hasFollowingBody(
                        in: source, at: next, limit: range.upperBound, braceEnds: &braceEnds
                    )))
                let kind = context.kind(
                    for: word,
                    followedBy: following.first,
                    isCall: isCall,
                    isLabel: context.canStartLabel && isLabel(word, in: source, after: next, limit: range.upperBound),
                    trivia: source[end..<next]
                )
                if kind == .keyword { keyword = word }
                append(
                    kind,
                    range: index..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
            } else if isOperatorCharacter(source[index]) {
                let end = operatorEnd(in: source, startingAt: index, limit: range.upperBound, scanner: &regexScanner)
                append(
                    .operator,
                    range: index..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
            } else {
                source.formIndex(after: &index)
            }

            context.record(source[start..<index], keyword: keyword)
        }
    }

    private func appendLineComment(
        in source: String,
        startingAt index: inout String.Index,
        limit: String.Index,
        inheritedScopes: [String],
        into tokens: inout [SyntaxToken]
    ) {
        let start = index
        let isDocumentation = source[index...].hasPrefix("///") || source[index...].hasPrefix("//!")

        while index < limit, source[index].isSourceNewline == false {
            source.formIndex(after: &index)
        }

        append(
            isDocumentation ? .documentationComment : .comment,
            range: start..<index,
            inheritedScopes: inheritedScopes,
            into: &tokens
        )
    }

    private func appendBlockComment(
        in source: String,
        startingAt index: inout String.Index,
        limit: String.Index,
        inheritedScopes: [String],
        into tokens: inout [SyntaxToken]
    ) {
        let start = index
        let isDocumentation = source[index...].hasPrefix("/**") || source[index...].hasPrefix("/*!")
        index = blockCommentEnd(in: source, startingAt: index, limit: limit)

        append(
            isDocumentation ? .documentationComment : .comment,
            range: start..<index,
            inheritedScopes: inheritedScopes,
            into: &tokens
        )
    }

    private func appendString(
        in source: String,
        startingAt index: inout String.Index,
        limit: String.Index,
        inheritedScopes: [String],
        into tokens: inout [SyntaxToken]
    ) {
        guard let opening = stringOpening(in: source, at: index, limit: limit) else { return }

        let start = index
        var cursor = opening.contentStart
        var segmentStart = start

        while cursor < limit {
            // An unfinished single-line literal must not consume the next statement.
            if opening.quoteCount == 1, source[cursor].isSourceNewline { break }

            if closesString(
                in: source,
                at: cursor,
                quoteCount: opening.quoteCount,
                hashCount: opening.hashCount,
                limit: limit
            ) {
                let end = advanced(
                    in: source,
                    from: cursor,
                    by: opening.quoteCount + opening.hashCount,
                    limit: limit
                )
                append(
                    .string,
                    range: segmentStart..<end,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                index = end
                return
            }

            if let expressionStart = interpolationExpressionStart(
                in: source,
                at: cursor,
                hashCount: opening.hashCount,
                limit: limit
            ) {
                let expressionEnd = delimiterBoundary(
                    in: source,
                    startingAt: expressionStart,
                    limit: limit,
                    enclosingString: opening
                )
                // Beyond the limit, keep the expression in its string segment. Matching
                // still visits every delimiter so the rest of the file stays in context.
                if inheritedScopes.count > StringInterpolations.maximumDepth {
                    cursor = expressionEnd
                    continue
                }

                append(
                    .string,
                    range: segmentStart..<cursor,
                    inheritedScopes: inheritedScopes,
                    into: &tokens
                )
                append(
                    .operator,
                    range: cursor..<expressionStart,
                    inheritedScopes: inheritedScopes + ["interpolation"],
                    into: &tokens
                )

                scan(
                    source,
                    range: expressionStart..<expressionEnd,
                    inheritedScopes: inheritedScopes + ["interpolation"],
                    into: &tokens
                )

                guard expressionEnd < limit, source[expressionEnd] == ")" else {
                    cursor = expressionEnd
                    segmentStart = expressionEnd
                    continue
                }
                let afterClosing = source.index(after: expressionEnd)
                append(
                    .operator,
                    range: expressionEnd..<afterClosing,
                    inheritedScopes: inheritedScopes + ["interpolation"],
                    into: &tokens
                )
                cursor = afterClosing
                segmentStart = afterClosing
                continue
            }

            if let escapeEnd = escapeSequenceEnd(
                in: source,
                at: cursor,
                hashCount: opening.hashCount,
                limit: limit
            ) {
                cursor = escapeEnd
            } else {
                source.formIndex(after: &cursor)
            }
        }

        append(
            .string,
            range: segmentStart..<cursor,
            inheritedScopes: inheritedScopes,
            into: &tokens
        )
        index = cursor
    }

    /// A brace following a condition normally opens its body. In
    /// `if items.contains { ... } { ... }` the first brace opens a closure.
    private func hasFollowingBody(
        in source: String, at brace: String.Index, limit: String.Index,
        braceEnds: inout [String.Index: String.Index]
    ) -> Bool {
        // The outer condition has to visit every nested body anyway. Remember
        // both matching braces and unfinished bodies for later conditions.
        let end: String.Index
        if let cached = braceEnds[brace] {
            end = cached
        } else {
            end = delimiterBoundary(
                in: source,
                startingAt: source.index(after: brace),
                limit: limit,
                opening: "{",
                closing: "}"
            ) { braceEnds[$0] = $1 }
        }
        guard end < limit else { return false }
        let next = nextSignificantIndex(in: source, from: source.index(after: end), limit: limit)
        return next < limit && source[next] == "{"
    }

    /// Stop at the matching delimiter or an unfinished fragment's boundary.
    /// A nested string can span lines even inside single-line interpolation.
    private func delimiterBoundary(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index,
        opening: Character = "(",
        closing: Character = ")",
        enclosingString: SwiftStringOpening? = nil,
        recordBrace: (String.Index, String.Index) -> Void = { _, _ in }
    ) -> String.Index {
        var cursor = start
        var depth = 1
        // An interpolation suspends its string and starts a fresh parenthesis count.
        // Use an explicit stack here, including when looking ahead for a condition body.
        var suspended = [(literal: SwiftStringOpening, depth: Int)]()
        var pendingString: SwiftStringOpening?
        var recoveryQuote: String.Index?
        var nestedBraces = [String.Index]()
        var regexScanner = SwiftRegexScanner()

        while cursor < limit {
            if let literal = pendingString {
                let segment = stringSegmentEnd(in: source, startingAt: cursor, opening: literal, limit: limit)
                pendingString = nil
                cursor = segment.end
                if segment.interpolates {
                    suspended.append((literal, depth))
                    depth = 1
                }
                continue
            }
            if source[cursor].isSourceNewline {
                if let parent = suspended.last {
                    if parent.literal.quoteCount == 1 {
                        depth = parent.depth
                        suspended.removeLast()
                        continue
                    }
                } else if enclosingString?.quoteCount == 1 {
                    return recoveryQuote ?? cursor
                }
            }
            if source[cursor] == "`" {
                // A raw identifier can contain delimiters, quotes and comment markers.
                cursor = backtickedIdentifierEnd(in: source, startingAt: cursor, limit: limit)
            } else if source[cursor...].hasPrefix("//") {
                while cursor < limit, source[cursor].isSourceNewline == false {
                    source.formIndex(after: &cursor)
                }
            } else if source[cursor...].hasPrefix("/*") {
                cursor = blockCommentEnd(in: source, startingAt: cursor, limit: limit)
            } else if let regexEnd = regexLiteralEnd(in: source, startingAt: cursor, limit: limit, scanner: &regexScanner) {
                cursor = regexEnd
            } else if let literal = stringOpening(in: source, at: cursor, limit: limit) {
                // A closing quote after a missing ')' looks like a nested string.
                // Only use it for recovery if the normal delimiter search fails.
                if suspended.isEmpty, depth == 1, recoveryQuote == nil, let enclosingString,
                   endsStringStatement(in: source, at: cursor, opening: enclosingString, limit: limit) {
                    recoveryQuote = cursor
                }
                pendingString = literal
                cursor = literal.contentStart
            } else if source[cursor] == "#" {
                cursor = source[cursor..<limit].prefix { $0 == "#" }.endIndex
            } else if source[cursor] == (suspended.isEmpty ? opening : "(") {
                if suspended.isEmpty, opening == "{" { nestedBraces.append(cursor) }
                depth += 1
                source.formIndex(after: &cursor)
            } else if source[cursor] == (suspended.isEmpty ? closing : ")") {
                if suspended.isEmpty, let brace = nestedBraces.popLast() {
                    recordBrace(brace, cursor)
                }
                depth -= 1
                if depth == 0 {
                    guard let parent = suspended.popLast() else { return cursor }
                    depth = parent.depth
                    pendingString = parent.literal
                }
                source.formIndex(after: &cursor)
            } else {
                source.formIndex(after: &cursor)
            }
        }

        for brace in nestedBraces { recordBrace(brace, limit) }
        return recoveryQuote ?? limit
    }

    private func endsStringStatement(
        in source: String,
        at index: String.Index,
        opening: SwiftStringOpening,
        limit: String.Index
    ) -> Bool {
        guard closesString(in: source, at: index, quoteCount: opening.quoteCount, hashCount: opening.hashCount, limit: limit) else {
            return false
        }
        var next = advanced(in: source, from: index, by: opening.quoteCount + opening.hashCount, limit: limit)
        while next < limit, source[next] == " " || source[next] == "\t" {
            source.formIndex(after: &next)
        }
        return next == limit || source[next].isSourceNewline || source[next] == ";"
    }

    private func stringSegmentEnd(
        in source: String,
        startingAt start: String.Index,
        opening: SwiftStringOpening,
        limit: String.Index
    ) -> (end: String.Index, interpolates: Bool) {
        var cursor = start

        while cursor < limit {
            if opening.quoteCount == 1, source[cursor].isSourceNewline { return (cursor, false) }

            if closesString(
                in: source,
                at: cursor,
                quoteCount: opening.quoteCount,
                hashCount: opening.hashCount,
                limit: limit
            ) {
                let end = advanced(
                    in: source,
                    from: cursor,
                    by: opening.quoteCount + opening.hashCount,
                    limit: limit
                )
                return (end, false)
            }

            if let expressionStart = interpolationExpressionStart(
                in: source,
                at: cursor,
                hashCount: opening.hashCount,
                limit: limit
            ) {
                return (expressionStart, true)
            } else if let escapeEnd = escapeSequenceEnd(
                in: source,
                at: cursor,
                hashCount: opening.hashCount,
                limit: limit
            ) {
                cursor = escapeEnd
            } else {
                source.formIndex(after: &cursor)
            }
        }

        return (limit, false)
    }

    private func blockCommentEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index
    ) -> String.Index {
        var cursor = advanced(in: source, from: start, by: 2, limit: limit)
        var depth = 1

        while cursor < limit, depth > 0 {
            if source[cursor...].hasPrefix("/*") {
                depth += 1
                cursor = advanced(in: source, from: cursor, by: 2, limit: limit)
            } else if source[cursor...].hasPrefix("*/") {
                depth -= 1
                cursor = advanced(in: source, from: cursor, by: 2, limit: limit)
            } else {
                source.formIndex(after: &cursor)
            }
        }

        return cursor
    }

    private func regexLiteralEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index,
        scanner: inout SwiftRegexScanner
    ) -> String.Index? {
        if let rawEnd = scanner.rawRegexEnd(in: source, startingAt: start, limit: limit) {
            return rawEnd
        }

        guard source[start].unicodeScalars.first == "/",
              canStartBareRegex(in: source, at: start),
              source[start...].hasPrefix("//") == false,
              source[start...].hasPrefix("/*") == false else {
            return nil
        }

        var cursor = source.index(after: start)
        // A bare regex can't start with whitespace. This also disambiguates
        // division after postfix operators, such as number! / 2 / 3.
        // A combining mark on the opening slash already starts the pattern.
        guard cursor < limit, source[start] != "/" || !source[cursor].isWhitespace else { return nil }
        var isEscaped = false
        var parenthesisDepth = 0
        var afterSpace: String.Index?

        while cursor < limit, source[cursor].isSourceNewline == false {
            let character = source[cursor]

            if isEscaped {
                isEscaped = false
            } else if character == "\\" {
                isEscaped = true
            } else if character == "[" {
                cursor = scanner.characterClassEnd(in: source, from: cursor, limit: limit)
                continue
            } else if character == "(" {
                parenthesisDepth += 1
            } else if character == ")" {
                // A bare regex cannot cross the end of a call or interpolation.
                guard parenthesisDepth > 0 else { return nil }
                parenthesisDepth -= 1
            } else if character == " " || character == "\t" {
                afterSpace = source.index(after: cursor)
            } else if character == "/" {
                // A candidate ending after an unescaped space or at a comment
                // opener belongs to the surrounding expression instead.
                guard cursor != afterSpace, !source[cursor..<limit].hasPrefix("//"),
                      !source[cursor..<limit].hasPrefix("/*") else { return nil }
                return source.index(after: cursor)
            }

            source.formIndex(after: &cursor)
        }

        return nil
    }

    private func canStartBareRegex(in source: String, at index: String.Index) -> Bool {
        guard index > source.startIndex else { return true }
        var cursor = index

        while cursor > source.startIndex {
            let previous = source.index(before: cursor)
            // A previous line may end in a comment, which cannot be an operand.
            if source[previous].isSourceNewline { return true }
            if source[previous].isWhitespace {
                cursor = previous
            } else {
                let character = source[previous]

                if character == "!", isPostfixUnwrap(in: source, at: previous) {
                    // try! introduces an expression. entry! and value.try! are operands.
                    let prefix = source[..<previous]
                    guard prefix.hasSuffix("try") else { return false }
                    guard let beforeTry = prefix.dropLast(3).last else { return true }
                    return beforeTry != "." && !isIdentifierBody(beforeTry)
                }
                if "([{,:;".contains(character) || isOperatorCharacter(character) {
                    return true
                }

                guard isIdentifierBody(character) else { return false }
                var wordStart = previous

                while wordStart > source.startIndex {
                    let candidate = source.index(before: wordStart)
                    guard isIdentifierBody(source[candidate]) else { break }
                    wordStart = candidate
                }

                if wordStart > source.startIndex, source[source.index(before: wordStart)] == "." { return false }
                return Self.regexPrefixKeywords.contains(String(source[wordStart...previous]))
            }
        }

        return true
    }

    private func stringOpening(
        in source: String,
        at start: String.Index,
        limit: String.Index
    ) -> SwiftStringOpening? {
        var quote = start
        var hashCount = 0

        while quote < limit, source[quote] == "#" {
            hashCount += 1
            source.formIndex(after: &quote)
        }

        guard quote < limit, source[quote] == "\"" else { return nil }

        // In a raw string, the first two characters of the contents can be quotes.
        // A raw multiline opening delimiter must end the line.
        let remaining = source[quote..<limit]
        let multiline = remaining.hasPrefix("\"\"\"") && (hashCount == 0 || remaining.dropFirst(3).first?.isSourceNewline == true)
        let quoteCount = multiline ? 3 : 1
        let contentStart = advanced(in: source, from: quote, by: quoteCount, limit: limit)
        return SwiftStringOpening(
            hashCount: hashCount,
            quoteCount: quoteCount,
            contentStart: contentStart
        )
    }

    private func closesString(
        in source: String,
        at index: String.Index,
        quoteCount: Int,
        hashCount: Int,
        limit: String.Index
    ) -> Bool {
        var candidate = index

        for _ in 0..<quoteCount {
            guard candidate < limit, source[candidate] == "\"" else { return false }
            source.formIndex(after: &candidate)
        }

        for _ in 0..<hashCount {
            guard candidate < limit, source[candidate] == "#" else { return false }
            source.formIndex(after: &candidate)
        }

        return true
    }

    private func interpolationExpressionStart(
        in source: String,
        at index: String.Index,
        hashCount: Int,
        limit: String.Index
    ) -> String.Index? {
        guard source[index] == "\\" else { return nil }
        var candidate = source.index(after: index)

        for _ in 0..<hashCount {
            guard candidate < limit, source[candidate] == "#" else { return nil }
            source.formIndex(after: &candidate)
        }

        guard candidate < limit, source[candidate] == "(" else { return nil }
        return source.index(after: candidate)
    }

    private func escapeSequenceEnd(
        in source: String,
        at index: String.Index,
        hashCount: Int,
        limit: String.Index
    ) -> String.Index? {
        guard source[index] == "\\" else { return nil }
        var candidate = source.index(after: index)

        for _ in 0..<hashCount {
            guard candidate < limit, source[candidate] == "#" else { return nil }
            source.formIndex(after: &candidate)
        }

        guard candidate < limit, source[candidate].isSourceNewline == false else { return candidate }
        return source.index(after: candidate)
    }

    private func numberEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index,
        isTupleIndex: Bool
    ) -> String.Index {
        var index = start
        var radix = 10

        if source[index] == "0" {
            let prefix = source.index(after: index)
            if prefix < limit {
                switch source[prefix] {
                case "b", "B":
                    radix = 2
                    index = source.index(after: prefix)
                case "o", "O":
                    radix = 8
                    index = source.index(after: prefix)
                case "x", "X":
                    radix = 16
                    index = source.index(after: prefix)
                default:
                    break
                }
            }
        }

        consumeDigits(in: source, radix: radix, index: &index, limit: limit)

        // The digits in pair.0.1 are two successive member accesses.
        guard !isTupleIndex, radix == 10 || radix == 16 else { return index }
        let integerEnd = index
        consumeFraction(in: source, radix: radix, index: &index, limit: limit)
        let exponentStart = index
        consumeExponent(in: source, radix: radix, index: &index, limit: limit)

        // Without a p exponent, the dot in 0xFF.description begins a member.
        if radix == 16, index == exponentStart { return integerEnd }
        return index
    }

    private func consumeDigits(
        in source: String,
        radix: Int,
        index: inout String.Index,
        limit: String.Index
    ) {
        while index < limit, isDigit(source[index], radix: radix) || source[index] == "_" {
            source.formIndex(after: &index)
        }
    }

    private func consumeFraction(
        in source: String,
        radix: Int,
        index: inout String.Index,
        limit: String.Index
    ) {
        guard index < limit, source[index] == "." else { return }
        let firstDigit = source.index(after: index)
        guard firstDigit < limit, isDigit(source[firstDigit], radix: radix) else { return }
        index = firstDigit
        consumeDigits(in: source, radix: radix, index: &index, limit: limit)
    }

    private func consumeExponent(
        in source: String,
        radix: Int,
        index: inout String.Index,
        limit: String.Index
    ) {
        guard index < limit else { return }
        let marker = source[index]
        let isExponent = radix == 10
            ? marker == "e" || marker == "E"
            : marker == "p" || marker == "P"
        guard isExponent else { return }

        var candidate = source.index(after: index)
        if candidate < limit, source[candidate] == "+" || source[candidate] == "-" {
            source.formIndex(after: &candidate)
        }

        let digitsStart = candidate
        consumeDigits(in: source, radix: 10, index: &candidate, limit: limit)
        guard source[digitsStart..<candidate].contains(where: \.isNumber) else { return }
        index = candidate
    }

    /// Look past trivia without consuming it. The scanner still emits comment tokens.
    private func nextSignificantIndex(
        in source: String,
        from start: String.Index,
        limit: String.Index
    ) -> String.Index {
        var cursor = start
        while cursor < limit {
            if source[cursor].isWhitespace {
                source.formIndex(after: &cursor)
            } else if source[cursor...].hasPrefix("/*") {
                cursor = blockCommentEnd(in: source, startingAt: cursor, limit: limit)
            } else if source[cursor...].hasPrefix("//") {
                while cursor < limit, source[cursor].isSourceNewline == false {
                    source.formIndex(after: &cursor)
                }
            } else {
                break
            }
        }
        return cursor
    }

    /// Recognize both a call-site label and a declaration such as `for id: Int`.
    private func isLabel(_ word: String, in source: String, after next: String.Index, limit: String.Index) -> Bool {
        guard next < limit else { return false }
        if source[next] == ":" { return true }
        guard !["let", "var", "inout", "borrowing", "consuming", "isolated", "sending"].contains(word) else { return false }
        guard isIdentifierHead(source[next]) else { return false }
        let end = identifierEnd(in: source, startingAt: next, limit: limit)
        let colon = nextSignificantIndex(in: source, from: end, limit: limit)
        return colon < limit && source[colon] == ":"
    }

    private func prefixedIdentifierEnd(
        in source: String,
        startingAt start: String.Index,
        prefix: Character,
        limit: String.Index
    ) -> String.Index? {
        guard source[start] == prefix else { return nil }
        let bodyStart = source.index(after: start)
        guard bodyStart < limit, isIdentifierHead(source[bodyStart]) else { return nil }
        return identifierEnd(in: source, startingAt: bodyStart, limit: limit)
    }

    private func dollarIdentifierEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index
    ) -> String.Index? {
        guard source[start] == "$" else { return nil }
        var cursor = source.index(after: start)
        guard cursor < limit, isIdentifierBody(source[cursor]) else { return nil }
        while cursor < limit, isIdentifierBody(source[cursor]) {
            source.formIndex(after: &cursor)
        }
        return cursor
    }

    private func keyPathComponentEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index
    ) -> String.Index? {
        guard source[start] == "\\" else { return nil }
        var cursor = source.index(after: start)
        var hasComponentSeparator = false

        if cursor < limit, source[cursor] == "." {
            hasComponentSeparator = true
            source.formIndex(after: &cursor)
        }

        guard cursor < limit, isIdentifierHead(source[cursor]) else { return nil }
        cursor = identifierEnd(in: source, startingAt: cursor, limit: limit)

        while cursor < limit {
            while cursor < limit, source[cursor] == "?" || source[cursor] == "!" {
                source.formIndex(after: &cursor)
            }

            guard cursor < limit, source[cursor] == "." else { break }
            let componentStart = source.index(after: cursor)
            guard componentStart < limit, isIdentifierHead(source[componentStart]) else { break }
            hasComponentSeparator = true
            cursor = identifierEnd(in: source, startingAt: componentStart, limit: limit)
        }

        return hasComponentSeparator ? cursor : nil
    }

    private func backtickedIdentifierEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index
    ) -> String.Index {
        var cursor = source.index(after: start)
        while cursor < limit, !source[cursor].isNewline {
            if source[cursor] == "`" {
                return source.index(after: cursor)
            }
            source.formIndex(after: &cursor)
        }
        return cursor
    }

    private func identifierEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index
    ) -> String.Index {
        var cursor = start
        while cursor < limit, isIdentifierBody(source[cursor]) {
            source.formIndex(after: &cursor)
        }
        return cursor
    }

    private func operatorEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index,
        scanner: inout SwiftRegexScanner
    ) -> String.Index {
        if source[start..<limit].hasPrefix("?.") || source[start..<limit].hasPrefix("!.") {
            return advanced(in: source, from: start, by: 2, limit: limit)
        }

        let firstEnd = source.index(after: start)
        var cursor = firstEnd
        lazy var isPrefixPosition = canStartBareRegex(in: source, at: start)
        while cursor < limit, isOperatorCharacter(source[cursor]) {
            // A dot can only continue a dot operator. In Box<Int>.value it begins member access.
            if source[cursor] == ".", source[start] != "." { break }
            if source[cursor].unicodeScalars.first == "/" {
                if source[cursor...].hasPrefix("//") || source[cursor...].hasPrefix("/*") { break }
                if cursor == firstEnd, source[start] == "!", isPostfixUnwrap(in: source, at: start) { break }
                // In prefix position a regex can directly follow any operator.
                // Require a matching literal so ^^/3 and 6 !/ 7 keep their operators.
                if isPrefixPosition, regexLiteralEnd(in: source, startingAt: cursor, limit: limit, scanner: &scanner) != nil {
                    break
                }
            }
            source.formIndex(after: &cursor)
        }
        return cursor
    }

    private func isPostfixUnwrap(in source: String, at index: String.Index) -> Bool {
        guard index > source.startIndex else { return false }
        let previous = source[source.index(before: index)]
        return isIdentifierBody(previous) || ")]}!`\"".contains(previous)
    }

    private func isOperatorCharacter(_ character: Character) -> Bool {
        if character.isASCII { return Self.operatorCharacters.contains(character) }
        guard let scalar = character.unicodeScalars.first else { return false }
        if scalar.isASCII { return Self.operatorCharacters.contains(Character(scalar)) }

        // Swift's Unicode operator-head ranges include arrows and punctuation as well as math symbols.
        switch scalar.value {
        case 0xA1...0xA7, 0xA9, 0xAB, 0xAC, 0xAE, 0xB0, 0xB1, 0xB6, 0xBB, 0xBF, 0xD7, 0xF7,
             0x2016...0x2017, 0x2020...0x2027, 0x2030...0x203E, 0x2041...0x2053, 0x2055...0x205E,
             0x2190...0x23FF, 0x2500...0x2775, 0x2794...0x2BFF, 0x2E00...0x2E7F,
             0x3001...0x3003, 0x3008...0x3020, 0x3030:
            return true
        default:
            return false
        }
    }

    private func isDigit(_ character: Character, radix: Int) -> Bool {
        guard character.isASCII else { return false }
        if let value = character.wholeNumberValue {
            return value < radix
        }
        return radix == 16 && "abcdefABCDEF".contains(character)
    }

    private func append(
        _ kind: SyntaxTokenKind,
        range: Range<String.Index>,
        inheritedScopes: [String],
        into tokens: inout [SyntaxToken]
    ) {
        guard range.isEmpty == false else { return }
        tokens.append(
            SyntaxToken(
                kind: kind,
                range: range,
                scopes: inheritedScopes + [kind.rawValue]
            )
        )
    }

    private func advanced(
        in source: String,
        from index: String.Index,
        by distance: Int,
        limit: String.Index
    ) -> String.Index {
        source.index(index, offsetBy: distance, limitedBy: limit) ?? limit
    }
}
