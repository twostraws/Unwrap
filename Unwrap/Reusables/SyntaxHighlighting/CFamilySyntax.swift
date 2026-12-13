//
//  CFamilySyntax.swift
//  Unwrap
//

/// Lexical rules shared by C, C++ and Objective-C.
nonisolated enum CFamilySyntax {
    static let stringDelimiters: [GenericNativeScanner.StringDelimiter] = ["", "u8", "u", "U", "L"].flatMap { prefix in
        [.init(prefix + "\"", closing: "\""), .init(prefix + "'", closing: "'")]
    }

    // Single operators use the scanner's fallback. In particular ** is two pointer stars.
    static let operators = [
        "<<=", ">>=", "...", "->", "++", "--", "<<", ">>", "<=", ">=", "==", "!=",
        "&&", "||", "*=", "/=", "%=", "+=", "-=", "&=", "^=", "|="
    ]

    static let builtins: Set<String> = {
        var names: Set<String> = [
            "NULL", "EOF", "FILE", "stdin", "stdout", "stderr", "EXIT_SUCCESS", "EXIT_FAILURE",
            "size_t", "ptrdiff_t", "intptr_t", "uintptr_t", "intmax_t", "uintmax_t", "max_align_t",
            "wchar_t", "wint_t", "char8_t", "char16_t", "char32_t", "time_t", "clock_t", "va_list",
            "SIZE_MAX", "INT_MIN", "INT_MAX", "UINT_MAX", "CHAR_BIT", "__func__", "__FILE__", "__LINE__",
            "__DATE__", "__TIME__", "__STDC__", "__STDC_VERSION__", "__VA_ARGS__", "__VA_OPT__",
            "__has_include", "__has_include_next", "__has_embed", "__has_c_attribute"
        ]

        for width in [8, 16, 32, 64] {
            for prefix in ["int", "uint", "int_least", "uint_least", "int_fast", "uint_fast"] {
                names.insert("\(prefix)\(width)_t")
            }
        }

        return names
    }()

    static func header(_ context: GenericNativeScanner.Context) -> SyntaxToken? {
        guard context.source[context.index] == "<" else { return nil }
        return context.token(.string, to: lineEnd(in: context.source, from: context.index, closing: ">"))
    }

    /// Comments can separate a declaration or call from the following punctuation.
    static func nextSignificantCharacter(in source: String, after start: String.Index) -> Character? {
        var index = start
        while index < source.endIndex {
            let character = source[index]
            if character.isWhitespace {
                source.formIndex(after: &index)
            } else if source[index...].hasPrefix("/*") {
                guard let close = source[index...].dropFirst(2).firstRange(of: "*/") else { return nil }
                index = close.upperBound
            } else if source[index...].hasPrefix("//") {
                index = lineEnd(in: source, from: index)
            } else {
                return character
            }
        }
        return nil
    }

    // Splice backslash-newline pairs before looking for the end of a comment or directive.
    static func lineEnd(in source: String, from start: String.Index, closing: Character? = nil) -> String.Index {
        var index = start
        var escaped = false
        while index < source.endIndex {
            let character = source[index]
            if character.isNewline && !escaped { break }
            source.formIndex(after: &index)
            if character == closing { break }
            escaped = character == "\\"
        }
        return index
    }
}
