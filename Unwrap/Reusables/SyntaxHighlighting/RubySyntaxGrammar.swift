//
//  RubySyntaxGrammar.swift
//  Unwrap
//

nonisolated struct RubySyntaxGrammar: InterpolatingSyntaxGrammar {
    private typealias Context = GenericNativeScanner.Context

    private static let scanner = GenericNativeScanner(
        configuration: .init(
            language: .ruby,
            keywords: [
                "BEGIN", "END", "__ENCODING__", "__FILE__", "__LINE__", "alias", "and", "begin", "break",
                "case", "class", "def", "do", "else", "elsif", "end", "ensure", "for", "if", "in", "module",
                "next", "nil", "not", "or", "redo", "rescue", "retry", "return", "self", "super", "then",
                "undef", "unless", "until", "when", "while", "yield"
            ],
            builtins: [
                "ARGF", "ARGV", "ArgumentError", "Array", "BasicObject", "Binding", "Class", "Comparable",
                "Complex", "DATA", "Data", "Dir", "ENV", "Encoding", "Enumerable", "Enumerator", "Errno",
                "Exception", "FalseClass", "Fiber", "File", "Float", "Hash", "IO", "IndexError", "Integer",
                "Kernel", "KeyError", "LoadError", "MatchData", "Math", "Method", "Module", "NameError",
                "NilClass", "NoMethodError", "NotImplementedError", "Numeric", "Object", "Proc", "Process",
                "RUBY_VERSION", "Random", "Range", "Rational", "Regexp", "RuntimeError", "STDERR", "STDIN",
                "STDOUT", "StandardError", "String", "Struct", "Symbol", "Thread", "Time", "TrueClass",
                "TypeError", "__dir__", "__method__", "abort", "at_exit", "attr_accessor", "attr_reader",
                "attr_writer", "catch", "eval", "exit", "extend", "fail", "gets", "include", "lambda", "load",
                "loop", "p", "prepend", "print", "printf", "private", "proc", "protected", "public", "puts",
                "raise", "rand", "require", "require_relative", "sleep", "system", "throw", "warn"
            ],
            typeDeclarationKeywords: ["class", "module"],
            functionDeclarationKeywords: ["def"],
            lineCommentMarkers: ["#"],
            operators: [
                "===", "<=>", "...", "<<=", ">>=", "&&=", "||=", "**=", "=>", "->", "::", "==", "!=",
                "<=", ">=", "&&", "||", "&.", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<",
                ">>", "**", "..", "=~", "!~"
            ],
            variablePrefixes: ["@@", "@", "$"],
            classifiesCapitalizedIdentifiersAsClasses: true,
            classifiesCallsBeforeBracesAsFunctions: true
        )
    )

    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken] {
        var literals = RubyLiteralScanner(source: source, interpolations: interpolations)
        return Self.scanner.tokens(in: source, customToken: { context in
            literals.token(in: context) ?? Self.specialName(in: context)
        }, classifyIdentifier: Self.kind)
    }

    private static func kind(_ context: Context, word: Substring, defaultKind: SyntaxTokenKind) -> SyntaxTokenKind {
        let following = context.source[word.endIndex...]
        if following.hasPrefix(":"), !following.hasPrefix("::"), context.previousText != "?" { return .property }

        // Ruby sends a message even when the caller leaves out the parentheses.
        if context.previousText == "." || context.previousText == "&." { return .function }
        if context.previousText == "::", word.first?.isUppercase == false { return .function }
        if context.previousText == "def", word != "self" { return .function }

        let next = following.drop(while: { $0.isWhitespace && !$0.isNewline })
        if defaultKind == .builtin, word.first?.isLowercase == true, isSetter(next) { return .identifier }
        // The short Kernel print helper is also a common block parameter.
        if word == "p", following.first != "(" {
            guard following.first?.isWhitespace == true, let argument = next.first,
                  !argument.isNewline, !")]}|,;".contains(argument) else { return .identifier }
        }
        if defaultKind == .identifier, next.hasPrefix("do"),
           context.endOfWord(from: next.startIndex) == next.dropFirst(2).startIndex {
            return .function
        }
        return defaultKind
    }

    private static func specialName(in context: Context) -> SyntaxToken? {
        let start = context.index
        let source = context.source
        let first = source[start]
        if first == "$", let end = specialGlobalEnd(in: source[start...].dropFirst()) {
            return context.token(.variable, to: end)
        }

        guard first.isLetter || first == "_" else {
            guard context.previousText == "def" || context.previousText == ".",
                  let end = operatorNameEnd(in: source[start...]) else { return nil }
            return context.token(.function, to: end)
        }

        let end = context.endOfWord(from: start)
        let suffix = source[end...]
        guard let next = suffix.first else { return nil }
        if next == "=" {
            guard isSetter(suffix), followsDef(context) else { return nil }
        } else {
            guard isMethodSuffix(suffix) else { return nil }
        }
        let word = source[start..<end]
        if suffix.dropFirst().first == ":", !suffix.dropFirst().hasPrefix("::") {
            return context.token(.property, to: source.index(after: end))
        }
        let kind: SyntaxTokenKind = word == "defined" && next == "?" ? .keyword : .function
        return context.token(kind, to: source.index(after: end))
    }

    /// Global punctuation names and match captures use the same boundaries
    /// in ordinary code and in shorthand interpolation such as #$1suffix.
    static func specialGlobalEnd(in text: Substring) -> String.Index? {
        guard let first = text.first else { return nil }
        if "~*&`'+=:<>/\\,;.\"@!$?".contains(first) { return text.dropFirst().startIndex }
        if first == "-", text.dropFirst().first?.isLetter == true { return text.dropFirst(2).startIndex }
        if "123456789".contains(first) {
            return text.drop(while: { $0.isASCII && $0.isNumber }).startIndex
        }
        return nil
    }

    private static func followsDef(_ context: Context) -> Bool {
        if context.previousText == "def" { return true }
        guard context.previousText == "." || context.previousText == "::",
              let receiver = context.beforePrevious else { return false }
        let prefix = context.source[..<receiver.range.lowerBound]
        guard let last = prefix.lastIndex(where: { !$0.isWhitespace }) else { return false }
        let name = prefix[...last].suffix(3)
        guard name == "def" else { return false }
        return prefix[..<name.startIndex].last?.isLetter != true
    }

    static func isSetter(_ suffix: Substring) -> Bool {
        suffix.first == "=" && !suffix.hasPrefix("=>") && !suffix.hasPrefix("==") && !suffix.hasPrefix("=~")
    }

    static func isMethodSuffix(_ suffix: Substring) -> Bool {
        suffix.first == "?" || suffix.first == "!" && !suffix.hasPrefix("!=") && !suffix.hasPrefix("!~")
    }

    static func operatorNameEnd(in text: Substring) -> String.Index? {
        let names = [
            "[]=", "[]", "<=>", "===", "==", "!=", "=~", "!~", "<=", ">=", "<<", ">>", "**",
            "+@", "-@", "+", "-", "*", "/", "%", "&", "|", "^", "~", "!", "<", ">", "`"
        ]
        guard let name = names.first(where: { text.hasPrefix($0) }) else { return nil }
        return text.dropFirst(name.count).startIndex
    }
}
