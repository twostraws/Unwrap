//
//  MarkdownLink.swift
//  Unwrap
//

nonisolated struct MarkdownLink {
    let destination: Substring
    let title: Substring?
    let end: String.Index

    var tokens: [SyntaxToken] {
        var result = [SyntaxToken]()
        if !destination.isEmpty { result.append(MarkdownSyntaxGrammar.token(.string, destination)) }
        if let title { result.append(MarkdownSyntaxGrammar.token(.string, title)) }
        return result
    }

    static func definition(in line: Substring) -> Self? {
        guard line.first == "[" else { return nil }
        let label = line.dropFirst().prefix { $0 != "]" && $0 != "[" }
        let suffix = line[label.endIndex...]
        guard !label.allSatisfy(\.isWhitespace), suffix.hasPrefix("]:") else { return nil }
        return Self(suffix.dropFirst(2), isDefinition: true)
    }

    /// Inline links and reference definitions share the same destination and optional title.
    init?(_ content: Substring, isDefinition: Bool = false) {
        let body = content.drop(while: \.isWhitespace)
        if body.first == "<" {
            guard let url = Self.delimited(body, by: ">") else { return nil }
            destination = url
        } else {
            var remaining = body
            var depth = 0
            while let character = remaining.first, !character.isWhitespace {
                if character == "(" {
                    depth += 1
                    guard depth <= 32 else { return nil }
                } else if character == ")" {
                    guard depth > 0 else { break }
                    depth -= 1
                }
                remaining = remaining.dropFirst(character == "\\" ? 2 : 1)
            }
            guard depth == 0 else { return nil }
            destination = body[..<remaining.startIndex]
        }

        var suffix = body[destination.endIndex...].drop(while: \.isWhitespace)
        if suffix.startIndex > destination.endIndex, let quote = suffix.first, quote == "\"" || quote == "'" || quote == "(" {
            guard let label = Self.delimited(suffix, by: quote == "(" ? ")" : quote) else { return nil }
            title = label
            suffix = suffix[label.endIndex...].drop(while: \.isWhitespace)
        } else {
            title = nil
        }
        if isDefinition {
            guard !destination.isEmpty, suffix.isEmpty else { return nil }
            end = content.endIndex
        } else {
            guard suffix.first == ")" else { return nil }
            end = suffix.dropFirst().startIndex
        }
    }

    private static func delimited(_ body: Substring, by closer: Character) -> Substring? {
        var remaining = body.dropFirst()
        while let character = remaining.first {
            if character == closer { return body[...remaining.startIndex] }
            if closer == ">", character == "<" || character.isNewline { return nil }
            remaining = remaining.dropFirst(character == "\\" ? 2 : 1)
        }
        return nil
    }

    static func autolink(_ content: Substring) -> Substring? {
        let address = content.dropFirst().prefix { !$0.isWhitespace && $0 != ">" && $0 != "<" }
        guard address.endIndex < content.endIndex, content[address.endIndex] == ">" else { return nil }
        let scheme = address.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || "+.-".contains($0)) }
        if (2...32).contains(scheme.count), scheme.first?.isLetter == true, address[scheme.endIndex...].first == ":" {
            return content[...address.endIndex]
        }
        guard let at = address.firstIndex(of: "@"),
              address[..<at].wholeMatch(of: #/[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+/#) != nil else { return nil }
        let domain = address[at...].dropFirst()
        let labels = domain.split(separator: ".", omittingEmptySubsequences: false)
        let valid = labels.allSatisfy { label in
            label.wholeMatch(of: #/[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?/#) != nil
        }
        return valid ? content[...address.endIndex] : nil
    }
}
