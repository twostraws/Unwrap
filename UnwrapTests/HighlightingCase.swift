//
//  HighlightingCase.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

/// A short fragment with exact token boundaries. A substring inside a larger token
/// (for example, a keyword swallowed by a comment) must never satisfy an expectation.
struct HighlightingCase: Sendable, CustomTestStringConvertible {
    let source: String
    let expectations: [String: SyntaxTokenKind]

    nonisolated init(_ source: String, _ expectations: [String: SyntaxTokenKind]) {
        self.source = source
        self.expectations = expectations
    }

    nonisolated var testDescription: String { source.debugDescription }

    func highlighted(_ language: SyntaxLanguage) throws -> HighlightedCode {
        let result = try SyntaxHighlighter().highlight(source, language: language)
        #expect(result.language == language)
        #expect(result.source == source)
        result.validateRanges()
        return result
    }

    func check(_ language: SyntaxLanguage, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let result = try highlighted(language)

        for (text, kind) in expectations {
            let matches = result.tokens.filter { source[$0.range] == text }.map(\.kind)
            #expect(matches.contains(kind), "Expected \(text.debugDescription) to be \(kind) in \(source.debugDescription)", sourceLocation: sourceLocation)
        }
    }
}
