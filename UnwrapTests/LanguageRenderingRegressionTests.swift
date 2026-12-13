//
//  LanguageRenderingRegressionTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

@Suite("Rendering across bundled languages")
struct LanguageRenderingRegressionTests {
    @Test("Partial input is lossless in both renderers", arguments: SyntaxLanguage.bundled)
    func partialInput(_ language: SyntaxLanguage) throws {
        let source = "title = \"Café <a> & 'b'\"\r\n/* \\(十 + 2)"
        let highlighter = SyntaxHighlighter()
        var fragment = ""

        for character in source {
            fragment.append(character)
            let highlighted = try highlighter.highlight(fragment, language: language)
            highlighted.validateRanges()
            let attributed = AttributedStringSyntaxRenderer().render(highlighted, theme: .github, variant: .light)
            #expect(String(attributed.characters).utf8.elementsEqual(fragment.utf8))

            let html = HTMLSyntaxRenderer().render(highlighted, theme: .xcode, variant: .dark)
            let text = html.replacing(/<\/?(?:pre|code|span)\b[^>]*>/, with: "")
            let expected = fragment
                .replacing("&", with: "&amp;")
                .replacing("<", with: "&lt;")
                .replacing(">", with: "&gt;")
                .replacing("\"", with: "&quot;")
                .replacing("'", with: "&#39;")
            #expect(text == expected)
        }
    }

    @Test("A combining mark cannot prevent escaping a preceding HTML delimiter", arguments: SyntaxLanguage.bundled)
    func combiningMarks(_ language: SyntaxLanguage) throws {
        let source = "a <\u{301} b &\u{301} c >\u{301} d"
        let highlighted = try SyntaxHighlighter().highlight(source, language: language)
        let html = HTMLSyntaxRenderer().render(highlighted, theme: .xcode, variant: .light)
        #expect(html.contains("&lt;\u{301}"))
        #expect(html.contains("&amp;\u{301}"))
        #expect(html.contains("&gt;\u{301}"))
    }
}
