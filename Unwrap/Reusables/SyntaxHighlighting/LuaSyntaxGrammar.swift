//
//  LuaSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct LuaSyntaxGrammar: SyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .lua,
            keywords: [
                "and", "break", "do", "else", "elseif", "end", "for", "function", "goto", "if", "in", "local",
                "nil", "not", "or", "repeat", "return", "then", "until", "while"
            ],
            builtins: [
                "_ENV", "_G", "_VERSION", "arg", "assert", "collectgarbage", "coroutine", "debug", "dofile", "error",
                "getmetatable", "io", "ipairs", "load", "loadfile", "math", "next", "os", "package", "pairs",
                "pcall", "print", "rawequal", "rawget", "rawlen", "rawset", "require", "select", "setmetatable",
                "string", "table", "tonumber", "tostring", "type", "utf8", "warn", "xpcall"
            ],
            operators: ["...", "..", "::", "//", "<<", ">>", "==", "~=", "<=", ">=", "#"]
        )
    )

    func tokens(in source: String) -> [SyntaxToken] {
        // Exact positions let comments intervene without carrying declaration
        // context across an unrelated token in unfinished code.
        var nextBinding: String.Index?
        var nextField: String.Index?
        var nextFunctionName: String.Index?
        return Self.scanner.tokens(in: source) { context in
            let text = source[context.index...]
            switch source[context.index] {
            case "#" where context.index == source.startIndex && text.hasPrefix("#!"):
                return context.token(.comment, to: text.firstIndex(where: \.isNewline) ?? text.endIndex)
            case "-" where text.hasPrefix("--"):
                return context.token(.comment, to: Self.commentEnd(text))
            case "[":
                if let delimiter = Self.longBracket(text) {
                    return context.token(.string, to: context.endOfString(delimiter))
                }
            case "'", "\"":
                return context.token(.string, to: Self.quotedEnd(text))
            case "{", ",", ";":
                nextField = Self.nextCode(text.dropFirst()).startIndex
            default:
                break
            }
            return nil
        } classifyIdentifier: { context, word, kind in
            let tail = Self.nextCode(source[word.endIndex...])
            if kind == .keyword {
                if word == "local" || word == "for" { nextBinding = tail.startIndex }
                if word == "function" {
                    if tail.first == "(" {
                        nextBinding = Self.nextCode(tail.dropFirst()).startIndex
                    } else {
                        nextFunctionName = tail.startIndex
                    }
                }
                return kind
            }

            // In function a.b:c(x), only c is the declared function.
            if context.index == nextFunctionName {
                if tail.first == "." || tail.first == ":" {
                    nextFunctionName = Self.nextCode(tail.dropFirst()).startIndex
                    if context.previousText == "." { return .property }
                    return kind == .builtin ? .builtin : .identifier
                }
                if tail.first == "(" { nextBinding = Self.nextCode(tail.dropFirst()).startIndex }
                return .function
            }

            // A list of locals can contain an attribute after each name.
            if context.index == nextBinding {
                let attribute = context.previousText == "<"
                let rest = attribute && tail.first == ">" ? Self.nextCode(tail.dropFirst()) : tail
                if rest.first == "," || rest.first == "<" {
                    nextBinding = Self.nextCode(rest.dropFirst()).startIndex
                }
                return attribute && (word == "const" || word == "close") ? .attribute : .identifier
            }

            if context.braceDepth > 0, context.index == nextField, tail.first == "=", !tail.hasPrefix("==") {
                return .property
            }
            return Self.nameKind(context, tail: tail, fallback: kind)
        }
    }

    private static func nameKind(_ context: Context, tail: Substring, fallback: SyntaxTokenKind) -> SyntaxTokenKind {
        let previous = context.previousText
        if previous == "goto" || (previous == "::" && tail.hasPrefix("::")) { return .identifier }
        if previous == ":" { return .function }

        // Lua permits a single literal string or table argument without parentheses.
        let call = tail.first == "(" || tail.first == "{" || tail.first == "'" || tail.first == "\"" || longBracket(tail) != nil
        if previous == "." { return call ? .function : .property }
        if fallback == .builtin { return .builtin }
        if call { return .function }

        // Only one dot selects a field. Two dots concatenate expressions.
        return fallback == .property ? .identifier : fallback
    }

    private static func nextCode(_ text: Substring) -> Substring {
        var rest = text.drop(while: \.isWhitespace)
        while rest.hasPrefix("--") {
            rest = rest[commentEnd(rest)...].drop(while: \.isWhitespace)
        }
        return rest
    }

    private static func commentEnd(_ text: Substring) -> String.Index {
        let body = text.dropFirst(2)
        if let delimiter = longBracket(body) {
            return scanner.endOfString(delimiter, in: text.base, from: body.startIndex)
        }
        return body.firstIndex(where: \.isNewline) ?? body.endIndex
    }

    private static func longBracket(_ text: Substring) -> GenericNativeScanner.StringDelimiter? {
        guard text.first == "[" else { return nil }
        let level = text.dropFirst().prefix { $0 == "=" }
        guard text[level.endIndex...].first == "[" else { return nil }
        return .init("[\(level)[", closing: "]\(level)]", escapeCharacter: nil, allowsNewlines: true)
    }

    private static func quotedEnd(_ text: Substring) -> String.Index {
        var rest = text.dropFirst()
        while let character = rest.first, !character.isNewline {
            rest = rest.dropFirst()
            if character == text.first { break }
            if character == "\\" {
                let skipWhitespace = rest.first == "z"
                rest = rest.dropFirst()
                if skipWhitespace { rest = rest.drop(while: \.isWhitespace) }
            }
        }
        return rest.startIndex
    }
}
