//
//  PythonSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct PythonSyntaxGrammar: InterpolatingSyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .python,
            keywords: [
                "None", "and", "as", "assert", "async", "await", "break", "class",
                "continue", "def", "del", "elif", "else", "except", "finally", "for", "from",
                "global", "if", "import", "in", "is", "lambda", "nonlocal", "not",
                "or", "pass", "raise", "return", "try", "while", "with", "yield"
            ],
            builtins: [
                "Ellipsis", "NotImplemented", "__debug__", "__file__", "__import__", "__name__",
                "abs", "aiter", "all", "anext", "any", "ascii", "bin", "bool", "breakpoint",
                "bytearray", "bytes", "callable", "chr", "classmethod", "compile", "complex",
                "delattr", "dict", "dir", "divmod", "enumerate", "eval", "exec", "filter",
                "float", "format", "frozenset", "getattr", "globals", "hasattr", "hash", "help",
                "hex", "id", "input", "int", "isinstance", "issubclass", "iter", "len", "list",
                "locals", "map", "max", "memoryview", "min", "next", "object", "oct", "open",
                "ord", "pow", "print", "property", "range", "repr", "reversed", "round", "set",
                "setattr", "slice", "sorted", "staticmethod", "str", "sum", "super", "tuple",
                "type", "vars", "zip"
            ],
            booleans: ["False", "True"],
            typeDeclarationKeywords: ["class", "type"],
            functionDeclarationKeywords: ["def"],
            lineCommentMarkers: ["#"],
            operators: [
                "**=", "//=", "<<=", ">>=", "...", ":=", "->", "**", "//", "<<", ">>",
                "==", "!=", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "@=", "@"
            ],
            classifiesCapitalizedIdentifiersAsClasses: true
        )
    )

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        var depth = 0
        var inPattern = false
        return Self.scanner.tokens(in: source) { context in
            switch source[context.index] {
            case "(", "[", "{":
                depth += 1
            case ")", "]", "}":
                depth = max(0, depth - 1)
            case ":" where depth == 0:
                inPattern = false
            case "@":
                return Self.atSign(context, depth: depth)
            default:
                if let end = PythonStringScanner.end(in: source, from: context.index, interpolations: interpolations) {
                    return context.token(.string, to: end)
                }
            }
            return nil
        } classifyIdentifier: { context, word, kind in
            if inPattern, word == "_" { return .keyword }
            let result = Self.identifierKind(context, word: word, kind: kind, depth: depth)
            if result == .keyword, word == "case" || word == "if" {
                inPattern = word == "case"
            }
            return result
        }
    }

    private static func previousOnLine(_ context: Context) -> Character? {
        let previous = context.source[..<context.index].reversed().first { !$0.isWhitespace || $0.isSourceNewline }
        return previous?.isSourceNewline == true ? nil : previous
    }

    private static func atSign(_ context: Context, depth: Int) -> SyntaxToken? {
        let source = context.source
        let next = source.index(after: context.index)
        guard next < source.endIndex, scanner.isIdentifierStart(source[next]) else { return nil }
        guard depth == 0, previousOnLine(context) == nil else {
            // Matrix multiplication can have no whitespace on either side.
            return context.token(.operator, to: next)
        }

        var end = context.endOfWord(from: next)
        while end < source.endIndex, source[end] == "." {
            let name = source.index(after: end)
            guard name < source.endIndex, scanner.isIdentifierStart(source[name]) else { break }
            end = context.endOfWord(from: name)
        }
        return context.token(.attribute, to: end)
    }

    private static func identifierKind(_ context: Context, word: Substring, kind: SyntaxTokenKind, depth: Int) -> SyntaxTokenKind {
        let source = context.source
        if let previous = context.previous, previous.kind == .keyword,
           source[previous.range.upperBound..<context.index].allSatisfy({ $0.isWhitespace && !$0.isSourceNewline }) {
            switch context.previousText {
            case "def": return .function
            case "class", "type": return .className
            default: break
            }
        }

        if depth == 0, word == "match" || word == "case" || word == "type", previousOnLine(context) == nil {
            let rest = source[word.endIndex...].drop { $0.isWhitespace && !$0.isSourceNewline }
            if word == "type" {
                if let first = rest.first, scanner.isIdentifierStart(first) {
                    let end = context.endOfWord(from: rest.startIndex)
                    let next = context.nextNonWhitespace(after: end)
                    if next == "=" || next == "[" { return .keyword }
                }
            } else if isPatternHeader(rest) {
                return .keyword
            }
        }

        if kind == .function, word.first?.isUppercase == true { return .className }

        if kind == .builtin {
            let rest = source[word.endIndex...].drop { $0.isWhitespace && !$0.isSourceNewline }
            if context.previousText == "." {
                return rest.first == "(" ? .function : .property
            }
            // In 'def f(id: int = 0)' the binding is 'id', even though both
            // names are followed by punctuation used in parameter lists.
            if context.braceDepth == 0, rest.first == ":" || rest.first == "=", !rest.hasPrefix("==") {
                // A parameter annotation may continue on the next line.
                if depth > 0, context.previousText == ":" || context.previousText == "|" { return .builtin }
                switch previousOnLine(context) {
                case nil, "(", ",", ";": return .identifier
                default: break
                }
            }
        }
        return kind
    }

    /// Require a statement colon outside strings, comments and brackets. A call
    /// such as match(value, "a:b") must remain an ordinary function call.
    private static func isPatternHeader(_ rest: Substring) -> Bool {
        guard let first = rest.first, first != ":", first != "=" else { return false }
        let source = rest.base
        var index = rest.startIndex
        var depth = 0

        while index < source.endIndex {
            let character = source[index]
            if depth == 0 {
                if character == ":", !source[index...].hasPrefix(":=") { return true }
                if character.isSourceNewline || character == "#" || character == ";" { return false }
            }
            if character == "#" {
                while index < source.endIndex, !source[index].isSourceNewline {
                    source.formIndex(after: &index)
                }
            } else if let end = PythonStringScanner.end(in: source, from: index) {
                index = end
            } else {
                if "([{".contains(character) { depth += 1 }
                if ")]}".contains(character) { depth = max(0, depth - 1) }
                source.formIndex(after: &index)
            }
        }
        return false
    }
}
