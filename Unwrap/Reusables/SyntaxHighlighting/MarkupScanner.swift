//
//  MarkupScanner.swift
//  Unwrap
//

/// Text has no code syntax of its own. Only a tag or a character reference changes that.
nonisolated struct MarkupScanner {
    private var input: Substring
    private var result = [SyntaxToken]()
    private var isXML: Bool

    init(_ source: String, isXML: Bool) {
        self.isXML = isXML
        input = source[...]
    }

    mutating func scan() -> [SyntaxToken] {
        while let next = input.firstIndex(where: { $0 == "<" || $0 == "&" }) {
            input = input[next...]

            if input.first == "&" {
                scanReference()
            } else if input.hasPrefix("<!--") {
                scanComment()
            } else if input.hasPrefix("<![CDATA[") {
                let start = input
                skipThrough("]]>")
                emit(.string, start[..<input.startIndex])
            } else if input.hasPrefix("<!") {
                scanDeclaration()
            } else if consume("<?") {
                scanInstruction()
            } else {
                input.removeFirst()
                scanTag()
            }
        }

        return result
    }

    private mutating func scanTag() {
        let isClosing = consume("/")
        let name = takeName()
        guard !name.isEmpty else { return }
        emit(.tag, name)

        guard let type = scanAttributes(), !isClosing, !isXML else { return }
        scanHTMLContent(of: name.lowercased(), type: type)
    }

    /// Returns the content type, or nil if the tag is unfinished or self-closing.
    private mutating func scanAttributes() -> String? {
        var type = ""

        while let character = input.first, character != "<", character != ">" {
            if consume("/>") || consume("?>") { return nil }

            let name = take { !$0.isWhitespace && !"<>/=\"'".contains($0) }
            guard !name.isEmpty else {
                input.removeFirst()
                continue
            }

            emit(.attribute, name)
            input = input.drop(while: \.isWhitespace)
            guard input.first == "=" else { continue }
            emit(.operator, input.prefix(1))
            input.removeFirst()
            input = input.drop(while: \.isWhitespace)

            let value: Substring
            if input.first == "\"" || input.first == "'" {
                value = scanQuotedValue()
            } else {
                // An adjacent slash belongs to the unquoted value, e.g. a URL.
                value = take { !$0.isWhitespace && $0 != "<" && $0 != ">" }
                emit(.string, value)
            }

            if name.lowercased() == "type" {
                type = value.drop(while: \.isWhitespace).prefix { !$0.isWhitespace && $0 != ";" }.lowercased()
            }
        }

        return consume(">") ? type : nil
    }

    /// Backslashes are literal and attribute values can span lines.
    @discardableResult
    private mutating func scanQuotedValue() -> Substring {
        let start = input
        let quote = input.removeFirst()
        let contents: Substring
        if let end = input.firstIndex(of: quote) {
            contents = input[..<end]
            input = input[input.index(after: end)...]
        } else {
            // A missing quote shouldn't swallow all subsequent elements.
            contents = take { $0 != "<" && $0 != ">" }
        }
        emit(.string, start[..<input.startIndex])
        return contents
    }

    private mutating func scanInstruction() {
        let target = takeName()
        emit(.directive, target)

        if target == "xml" || target == "xml-stylesheet" {
            if target == "xml" { isXML = true }
            _ = scanAttributes()
        } else {
            skipThrough("?>")
        }
    }

    /// An internal DTD subset can contain more declarations, comments and quoted '>' characters.
    private mutating func scanDeclaration() {
        var depth = 0
        while let character = input.first {
            if input.hasPrefix("<!--") {
                scanComment()
            } else if consume("<!") {
                emit(.keyword, takeName())
            } else if character == "'" || character == "\"" {
                scanQuotedValue()
            } else if character == "<" {
                return
            } else {
                input.removeFirst()
                if character == "[" { depth += 1 }
                if character == "]" { depth = max(0, depth - 1) }
                if character == ">", depth == 0 { return }
            }
        }
    }

    private mutating func scanComment() {
        let start = input
        input.removeFirst(4)
        // HTML also ends an abruptly closed empty comment at <!--> or <!--->.
        if !consume(">") && !consume("->") {
            while let character = input.first {
                if character == "-", consume("-->") || consume("--!>") { break }
                input.removeFirst()
            }
        }
        emit(.comment, start[..<input.startIndex])
    }

    private mutating func skipThrough(_ delimiter: String) {
        let end = input.firstRange(of: delimiter)?.upperBound ?? input.endIndex
        input = input[end...]
    }

    private mutating func scanReference() {
        let start = input
        input.removeFirst()
        if consume("#") {
            let hex = consume("x") || consume("X")
            let digits = take { $0.isASCII && (hex ? $0.isHexDigit : $0.isNumber) }
            guard !digits.isEmpty else { return }
        } else if takeName().isEmpty {
            return
        }

        if consume(";") {
            emit(.builtin, start[..<input.startIndex])
        }
    }

    /// Find the HTML end tag before scanning embedded code. Even an unfinished string
    /// or a line comment in that code must stop at the end of the element.
    private mutating func scanHTMLContent(of name: String, type: String) {
        let allowsReferences = name == "textarea" || name == "title"
        guard allowsReferences || ["script", "style", "xmp", "iframe", "noembed", "noframes"].contains(name) else { return }
        // Standalone SVG and XML fragments can have CDATA without an XML declaration.
        if name != "textarea", input.drop(while: \.isWhitespace).hasPrefix("<![CDATA[") { return }

        let start = input
        while let character = input.first {
            if character == "<", input.hasPrefix("</") {
                let candidate = input.dropFirst(2).prefix(name.count)
                let delimiter = input[candidate.endIndex...].first
                if candidate.lowercased() == name,
                   delimiter == nil || delimiter == ">" || delimiter == "/" || delimiter?.isWhitespace == true {
                    break
                }
            }

            if allowsReferences && character == "&" {
                scanReference()
            } else {
                input.removeFirst()
            }
        }

        let body = start[..<input.startIndex]
        if name == "style", type.isEmpty || type == "text/css" {
            embed(CSSSyntaxGrammar(), in: body)
        } else if name == "script" {
            switch type {
            case "", "module", "text/javascript", "application/javascript", "text/ecmascript", "application/ecmascript":
                embed(ScalarDelimiterGrammar(JavaScriptSyntaxGrammar()), in: body)
            case "application/json", "text/json", "importmap", "speculationrules":
                embed(JSONSyntaxGrammar(), in: body)
            default:
                if type.hasSuffix("+json") { embed(JSONSyntaxGrammar(), in: body) }
            }
        }
    }

    private mutating func embed(_ grammar: some SyntaxGrammar, in body: Substring) {
        let code = String(body)
        for token in grammar.tokens(in: code) {
            let range = token.rebasedRange(from: code, to: body)
            result.append(SyntaxToken(kind: token.kind, range: range, scopes: ["source.markup"] + token.scopes))
        }
    }

    private mutating func takeName() -> Substring {
        guard let first = input.first, first.isLetter || first == "_" || first == ":" else {
            return input.prefix(0)
        }
        return take { $0.isLetter || $0.isNumber || "_:.-·".contains($0) }
    }

    private mutating func consume(_ prefix: String) -> Bool {
        guard input.hasPrefix(prefix) else { return false }
        input.removeFirst(prefix.count)
        return true
    }

    private mutating func take(while matches: (Character) -> Bool) -> Substring {
        let text = input.prefix(while: matches)
        input = input[text.endIndex...]
        return text
    }

    private mutating func emit(_ kind: SyntaxTokenKind, _ text: Substring) {
        guard !text.isEmpty else { return }
        result.append(SyntaxToken(kind: kind, range: text.startIndex..<text.endIndex, scopes: ["source.markup", kind.rawValue]))
    }
}
