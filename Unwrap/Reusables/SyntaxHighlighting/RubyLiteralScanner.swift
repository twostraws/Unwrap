//
//  RubyLiteralScanner.swift
//  Unwrap
//

/// A heredoc can be followed by more Ruby on its opening line, so pending
/// bodies are local to one scan, even when several fragments run concurrently.
nonisolated struct RubyLiteralScanner {
    private typealias Context = GenericNativeScanner.Context

    let source: String
    let interpolations: StringInterpolations
    var pendingBodies: ArraySlice<RubyHeredoc> = []
    private var assignedLocals = Set<Substring>()

    init(source: String, interpolations: StringInterpolations) {
        self.source = source
        self.interpolations = interpolations
    }

    mutating func token(in context: GenericNativeScanner.Context) -> SyntaxToken? {
        let start = context.index
        while let body = pendingBodies.first, start >= body.range.lowerBound {
            pendingBodies.removeFirst()
            if start < body.range.upperBound {
                if let end = body.interpolationEnd, start < end {
                    scanHeredoc(in: start..<end, enclosingDepth: body.enclosingDepth)
                }
                return context.token(.string, to: body.range.upperBound).inInterpolation(depth: body.enclosingDepth)
            }
        }

        let character = source[start]
        if character == "=" || character == "_" {
            // Once assigned, a local followed by <<ITEM is an operator
            // expression, even with no space before the constant.
            if character == "=", let previous = context.previous, previous.kind == .identifier,
               RubySyntaxGrammar.isSetter(source[start...]),
               source[previous.range.upperBound..<start].allSatisfy({ $0.isWhitespace && !$0.isNewline }) {
                assignedLocals.insert(context.previousText)
            }
            guard source[..<start].last?.isNewline != false, let end = commentEnd(in: source[start...]) else { return nil }
            return context.token(.comment, to: end)
        }
        if Self.quotes.contains(character) {
            let end = literalEnd(from: start, interpolates: character != "'")
            return context.token(.string, to: end)
        }
        guard ":/%<?".contains(character), canStartLiteral(context) else { return nil }

        let rest = source[start...].dropFirst()
        switch character {
        case ":":
            guard let end = symbolEnd(in: rest, context: context) else { return nil }
            return context.token(.string, to: end)
        case "/":
            let end = literalEnd(from: start, interpolates: true)
            return context.token(.regex, to: flagsEnd(from: end))
        case "%":
            return percentLiteral(in: rest, context: context)
        case "<":
            guard rest.first == "<", let end = heredocEnd(in: rest.dropFirst()) else { return nil }
            return context.token(.string, to: end)
        case "?":
            guard let first = rest.first, !first.isWhitespace else { return nil }
            if first == "\\" { return context.token(.string, to: characterEscapeEnd(in: rest.dropFirst())) }
            if first.isLetter, let next = rest.dropFirst().first, next.isLetter || next.isNumber || next == "_" { return nil }
            return context.token(.string, to: rest.dropFirst().startIndex)
        default:
            return nil
        }
    }

    /// With omitted parentheses, a literal argument has a space before
    /// its opening delimiter but no space just inside it (e.g. scan /abc/).
    private func canStartLiteral(_ context: Context) -> Bool {
        let prefix = source[..<context.index]
        guard let previous = prefix.last(where: { !$0.isWhitespace || $0.isNewline }) else { return true }
        if previous.isNewline || "([{,;".contains(previous) { return true }
        if ")]}".contains(previous) { return false }
        switch context.previous?.kind {
        case .operator:
            return context.previousText != "." && context.previousText != "&." && context.previousText != "::"
        case .keyword:
            if context.previousText == "super" || context.previousText == "yield" {
                return prefix.last?.isWhitespace == true && canStartArgument(source[context.index...], knownMethod: true)
            }
            return !["def", "class", "module", "nil", "self", "end", "redo", "retry", "__FILE__", "__LINE__", "__ENCODING__"].contains(context.previousText)
        case .builtin, .identifier, .function:
            guard prefix.last?.isWhitespace == true else { return false }
            if source[context.index] == "<", context.previous?.kind == .identifier,
               assignedLocals.contains(context.previousText) { return false }
            return canStartArgument(source[context.index...], knownMethod: context.previous?.kind != .identifier)
        default:
            return false
        }
    }

    func canStartArgument(_ text: Substring, knownMethod: Bool) -> Bool {
        let rest = text.dropFirst()
        guard let first = rest.first, !first.isWhitespace, first != "=" else { return false }
        // A bare word could also be a local. Don't let a division like
        // "n /2" absorb a closing brace or all the following lines.
        if text.first == "/", !knownMethod {
            return rest.first(where: { $0 == "/" || $0.isNewline }) == "/"
        }
        return true
    }

    func characterEscapeEnd(in text: Substring) -> String.Index {
        guard let first = text.first else { return text.endIndex }
        if first == "u", text.hasPrefix("u{") {
            let rest = text.dropFirst(2).drop(while: \.isHexDigit)
            return rest.first == "}" ? rest.dropFirst().startIndex : rest.startIndex
        }
        if first == "u" || first == "x" {
            return text.dropFirst().prefix(first == "u" ? 4 : 2).prefix(while: \.isHexDigit).endIndex
        }
        if "01234567".contains(first) {
            return text.prefix(3).prefix(while: { "01234567".contains($0) }).endIndex
        }
        return text.dropFirst().startIndex
    }

    private mutating func symbolEnd(in text: Substring, context: Context) -> String.Index? {
        guard let first = text.first, first != ":" else { return nil }
        if first == "'" || first == "\"" {
            return literalEnd(from: text.startIndex, interpolates: first != "'")
        }
        if first == "@" || first == "$" {
            let name = text.dropFirst(text.hasPrefix("@@") ? 2 : 1)
            return context.endOfWord(from: name.startIndex)
        }
        guard first.isLetter || first == "_" else { return RubySyntaxGrammar.operatorNameEnd(in: text) }
        let end = context.endOfWord(from: text.startIndex)
        let suffix = source[end...]
        if RubySyntaxGrammar.isSetter(suffix) || RubySyntaxGrammar.isMethodSuffix(suffix) {
            return source.index(after: end)
        }
        return end
    }

    func percentOpener(in text: Substring) -> (index: String.Index, interpolates: Bool)? {
        guard let first = text.first else { return nil }
        let hasType = "qQwWiIsrx".contains(first)
        let rest = hasType ? text.dropFirst() : text
        guard let delimiter = rest.first, !delimiter.isLetter, !delimiter.isNumber, hasType || !delimiter.isWhitespace else { return nil }
        return (rest.startIndex, !"qwis".contains(first))
    }

    private mutating func percentLiteral(in text: Substring, context: Context) -> SyntaxToken? {
        guard let opener = percentOpener(in: text) else { return nil }
        let end = literalEnd(from: opener.index, interpolates: opener.interpolates)
        if text.first == "r" { return context.token(.regex, to: flagsEnd(from: end)) }
        return context.token(.string, to: end)
    }

    private func flagsEnd(from start: String.Index) -> String.Index {
        source[start...].drop(while: { "imxouens".contains($0) }).startIndex
    }

    static let quotes: Set<Character> = ["\"", "'", "`"]

    func commentEnd(in text: Substring) -> String.Index? {
        if text.hasPrefix("__END__"), text.dropFirst(7).first?.isNewline != false { return text.endIndex }
        guard text.hasPrefix("=begin"), text.dropFirst(6).first?.isWhitespace != false else { return nil }

        var index = text.startIndex
        while let newline = text[index...].firstIndex(where: \.isNewline) {
            index = text.index(after: newline)
            let line = text[index...]
            if line.hasPrefix("=end"), line.dropFirst(4).first?.isWhitespace != false {
                return line.firstIndex(where: \.isNewline) ?? text.endIndex
            }
        }
        return text.endIndex
    }

    private mutating func heredocEnd(in text: Substring) -> String.Index? {
        guard let doc = RubyHeredoc(text, after: pendingBodies.last?.range.upperBound) else { return nil }
        if pendingBodies.isEmpty, text[doc.headerEnd..<doc.range.lowerBound].allSatisfy(\.isWhitespace) {
            if let end = doc.interpolationEnd { scanHeredoc(in: doc.range.lowerBound..<end) }
            return doc.range.upperBound
        }
        // Record interpolations only when reaching the body. Arguments after
        // this marker can contain their own interpolated strings first.
        pendingBodies.append(doc)
        return doc.headerEnd
    }
}
