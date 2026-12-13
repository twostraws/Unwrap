//
//  MarkdownContainer.swift
//  Unwrap
//

/// A list continues at its content column. A quote needs its marker on each block line.
nonisolated enum MarkdownContainer {
    case item(indent: Int)
    case quote

    func continuation(in line: Substring) -> Substring? {
        var rest = line
        switch self {
        case .item(let indent):
            var column = 0
            while column < indent {
                guard let first = rest.first, first == " " || first == "\t" else { return nil }
                column += first == " " ? 1 : 4 - column % 4
                rest = rest.dropFirst()
            }
        case .quote:
            rest = line.drop(while: { $0 == " " })
            guard rest.first == ">", line[..<rest.startIndex].count <= 3 else { return nil }
            rest = rest.dropFirst()
            if rest.first == " " || rest.first == "\t" { rest = rest.dropFirst() }
        }
        return rest
    }
}
