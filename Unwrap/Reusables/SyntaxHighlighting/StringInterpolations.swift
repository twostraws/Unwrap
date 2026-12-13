//
//  StringInterpolations.swift
//  Unwrap
//

/// Local to one scan. Literal scanners record nonoverlapping ranges in source
/// order, leaving the text between them in the surrounding literal's style.
nonisolated final class StringInterpolations {
    /// Bound scanner recursion and the number of scopes carried by each token.
    /// Delimiter matching still runs to the end of a deeper literal.
    static let maximumDepth = 16

    private(set) var spans = [InterpolationSpan]()

    func discardSpans(after end: String.Index) {
        while let last = spans.last, last.range.upperBound > end {
            spans.removeLast()
        }
    }

    /// A delimiter or a language-specific shorthand with a known role.
    func token(_ kind: SyntaxTokenKind, _ range: Range<String.Index>, depth: Int = 1) {
        guard !range.isEmpty else { return }
        spans.append(InterpolationSpan(range: range, depth: depth, kind: kind, grammar: nil))
    }

    /// Code to scan with a fresh instance of the surrounding language's lexical context.
    func expression(_ range: Range<String.Index>, depth: Int = 1, grammar: (any InterpolatingSyntaxGrammar)? = nil) {
        guard !range.isEmpty else { return }
        spans.append(InterpolationSpan(range: range, depth: depth, kind: nil, grammar: grammar))
    }
}
