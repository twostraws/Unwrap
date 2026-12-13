//
//  SyntaxToken.swift
//  Unwrap
//

nonisolated struct SyntaxToken: Equatable, Sendable {
    let kind: SyntaxTokenKind
    let range: Range<String.Index>
    let scopes: [String]

    func inInterpolation(depth: Int = 1) -> Self {
        guard depth > 0 else { return self }
        let count = min(depth, StringInterpolations.maximumDepth)
        var nestedScopes = scopes
        nestedScopes.insert(contentsOf: repeatElement("interpolation", count: count), at: min(1, scopes.count))
        return Self(kind: kind, range: range, scopes: nestedScopes)
    }

    /// A copied fragment starts at zero. Byte offsets map both boundaries back
    /// to the original source without counting characters from the beginning.
    func rebasedRange(from fragment: String, to original: Substring) -> Range<String.Index> {
        func originalIndex(_ index: String.Index) -> String.Index {
            let offset = fragment.utf8.distance(from: fragment.startIndex, to: index)
            return original.utf8.index(original.startIndex, offsetBy: offset)
        }
        return originalIndex(range.lowerBound)..<originalIndex(range.upperBound)
    }
}
