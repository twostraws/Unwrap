//
//  SyntaxHighlighterAdversarialTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

@Suite("Adversarial syntax highlighting")
struct SyntaxHighlighterAdversarialTests {
    @Test("A bad plug-in range cannot suppress a valid token or crash a renderer")
    func invalidScalarBoundaries() throws {
        let source = "\u{1D11E}abc"
        let other = "abcd"
        for boundary in [
            source.utf8.index(after: source.startIndex),
            String.Index(utf16Offset: 1, in: source),
            other.index(after: other.startIndex)
        ] {
            let grammar = AdversarialSyntaxGrammar(invalidBoundary: boundary)
            let code = try SyntaxHighlighter(additionalGrammars: [.swift: grammar]).highlight(source, language: .swift)
            // Require this before rendering. Slicing with a stale index can trap.
            try #require(code.tokens.map(\.kind) == [.code])
            #expect(code.tokens.first?.scopes == ["code"])
            checkRendering(code)
        }
    }

    @Test("Every grammar preserves scalar boundaries through edits", arguments: SyntaxLanguage.bundled)
    func damagedInput(_ language: SyntaxLanguage) throws {
        let highlighter = SyntaxHighlighter()
        let fragments = [
            "/*\u{301} \u{600}*/\r\n<>&'\u{200D}\"",
            "\u{202E}a\u{2069} = \u{0} \u{FEFF} \"e\u{301}\u{600}\" \u{85}",
            "a\u{200D}\u{FE0F} ${[\\(1)} \u{2028}\u{2029} </span><script>&amp;",
            "##\"\\##(f(\"#{a}\", \u{1D11E}\u{1D165}))\"##\r\n42"
        ]
        for fragment in fragments {
            let code = try highlighter.highlight(fragment, language: language)
            code.validateRanges()
            for token in code.tokens {
                try #require(token.range.lowerBound.samePosition(in: fragment.unicodeScalars) != nil)
                try #require(token.range.upperBound.samePosition(in: fragment.unicodeScalars) != nil)
            }
            checkRendering(code)
        }
    }

    private func checkRendering(_ code: HighlightedCode) {
        let attributed = AttributedStringSyntaxRenderer().render(code, theme: .xcode, variant: .light)
        #expect(String(attributed.characters).utf8.elementsEqual(code.source.utf8))
        let html = HTMLSyntaxRenderer().render(code, theme: .github, variant: .dark)
        let tags = /<\/?(?:pre|code|span)\b[^>]*>|&(?:quot|#39|amp|lt|gt);/.matchingSemantics(.unicodeScalar)
        let entities = ["&quot;": "\"", "&#39;": "'", "&amp;": "&", "&lt;": "<", "&gt;": ">"]
        let text = html.replacing(tags) { entities[String($0.output)] ?? "" }
        #expect(text.utf8.elementsEqual(code.source.utf8))
        #expect(!html.contains("<script>"))
    }
}
