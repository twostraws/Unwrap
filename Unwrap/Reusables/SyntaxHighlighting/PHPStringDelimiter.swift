//
//  PHPStringDelimiter.swift
//  Unwrap
//

/// While matching braces, nested strings and heredocs can hide a closing brace
/// or even the outer heredoc's label on a line of its own.
nonisolated enum PHPStringDelimiter {
    case quote(Character)
    case heredoc(label: Substring, isNowdoc: Bool)
    case expression

    static func heredoc(in text: inout Substring) -> Self? {
        guard text.hasPrefix("<<<") else { return nil }
        let header = text.dropFirst(3).drop { $0 == " " || $0 == "\t" }
        let quoted = header.first == "'" || header.first == "\""
        guard let label = PHPSyntaxGrammar.identifier(in: quoted ? header.dropFirst() : header) else { return nil }

        var rest = header[label.endIndex...]
        if quoted {
            guard rest.first == header.first else { return nil }
            rest = rest.dropFirst()
        }

        guard rest.first?.isNewline == true else { return nil }
        text = rest
        return .heredoc(label: label, isNowdoc: header.first == "'")
    }
}
