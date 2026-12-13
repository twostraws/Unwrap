//
//  InterpolationSpan.swift
//  Unwrap
//

nonisolated struct InterpolationSpan {
    let range: Range<String.Index>
    let depth: Int
    let kind: SyntaxTokenKind?
    /// Some languages apply the enclosing string's quote escapes inside expressions.
    let grammar: (any InterpolatingSyntaxGrammar)?
}
