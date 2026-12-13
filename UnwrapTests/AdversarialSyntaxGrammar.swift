//
//  AdversarialSyntaxGrammar.swift
//  UnwrapTests
//

@testable import Unwrap

/// A plug-in that mistakes code units for complete Unicode scalars.
nonisolated struct AdversarialSyntaxGrammar: SyntaxGrammar {
    let invalidBoundary: String.Index

    func tokens(in source: String) -> [SyntaxToken] {
        [
            SyntaxToken(kind: .keyword, range: source.startIndex..<invalidBoundary, scopes: []),
            SyntaxToken(kind: .number, range: invalidBoundary..<source.endIndex, scopes: []),
            SyntaxToken(kind: .code, range: source.startIndex..<source.endIndex, scopes: [])
        ]
    }
}
