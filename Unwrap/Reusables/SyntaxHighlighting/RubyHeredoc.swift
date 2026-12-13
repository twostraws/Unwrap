//
//  RubyHeredoc.swift
//  Unwrap
//

/// Ruby starts a heredoc's body on the following line, after any earlier
/// bodies declared on the same line. Both lexical passes need these bounds.
nonisolated struct RubyHeredoc {
    let headerEnd: String.Index
    let range: Range<String.Index>
    let interpolationEnd: String.Index?
    let enclosingDepth: Int

    init?(_ text: Substring, after previous: String.Index?, enclosingDepth: Int = 0) {
        self.enclosingDepth = enclosingDepth
        let indented = text.first == "-" || text.first == "~"
        let marker = indented ? text.dropFirst() : text
        guard let first = marker.first else { return nil }
        let name: Substring
        if RubyLiteralScanner.quotes.contains(first) {
            let rest = marker.dropFirst()
            guard let close = rest.firstIndex(where: { $0 == first || $0.isNewline }), rest[close] == first else { return nil }
            name = rest[..<close]
            headerEnd = text.index(after: close)
        } else {
            guard first.isLetter || first == "_" else { return nil }
            name = marker.prefix(while: { $0.isLetter || $0.isNumber || $0 == "_" })
            headerEnd = name.endIndex
        }

        let newline = text[(previous ?? headerEnd)...].firstIndex(where: \.isNewline)
        let body = newline.map { text.index(after: $0) } ?? text.endIndex
        var line = body
        while line < text.endIndex {
            let next = text[line...].firstIndex(where: \.isNewline) ?? text.endIndex
            let content = text[line..<next]
            if (indented ? content.drop(while: \.isWhitespace) : content) == name {
                range = body..<next
                interpolationEnd = first == "'" ? nil : line
                return
            }
            guard next < text.endIndex else { break }
            line = text.index(after: next)
        }
        range = body..<text.endIndex
        interpolationEnd = first == "'" ? nil : text.endIndex
    }
}
