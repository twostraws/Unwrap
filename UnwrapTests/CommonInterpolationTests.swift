//
//  CommonInterpolationTests.swift
//  UnwrapTests
//

import SwiftUI
import Testing
@testable import Unwrap

@Suite("Rendering interpolated code")
struct CommonInterpolationTests {
    @Test("A combining mark can belong to the literal after a shorthand name", arguments: [
        ("dart", "'$id\u{301}abc $next'", "id"),
        ("kotlin", "\"$id\u{301}abc $next\"", "id"),
        ("ps1", "\"$id\u{301}abc $next\"", "$id")
    ])
    func shorthand(language: String, source: String, name: String) throws {
        let code = try SyntaxHighlighter().highlight(source, languageIdentifier: language)
        code.validateRanges()
        let identifier = try #require(code.tokens.first { source[$0.range] == name })
        #expect(identifier.scopes.contains("interpolation"))
        let suffix = try #require(code.tokens.first { source[$0.range] == "\u{301}abc " })
        #expect(suffix.kind == .string)
        #expect(!suffix.scopes.contains("interpolation"))
    }

    @Test("Unicode separators follow the language's line and comment rules", arguments: [
        ("js", "`${\"before\u{2028}}after\" + next} tail`"),
        ("ts", "`${x // a\u{b}}b\n + next} tail`"),
        ("jsx", "`${/a\u{c}[}]/.test(next)} tail`"),
        ("tsx", "`${x // a\u{85}}b\n + next} tail`"),
        ("dart", "'before\u{2029} ${next} tail'"),
        ("dart", "'${x // a\u{2028}}b\n + next} tail'"),
        ("kotlin", "\"before\u{2028} ${next} tail\""),
        ("kotlin", "\"${x // a\u{2028}}b\n + next} tail\""),
        ("py", "f\"before\u{85} {next} tail\""),
        ("py", "f\"{x # a\u{2028}}b\n + next} tail\"")
    ])
    func lineEndings(language: String, source: String) throws {
        let code = try SyntaxHighlighter().highlight(source, languageIdentifier: language)
        code.validateRanges()
        let next = try #require(code.tokens.first { source[$0.range] == "next" })
        #expect(next.scopes.contains("interpolation"))
        #expect(code.tokens.last?.kind == .string)
        #expect(code.tokens.last?.scopes.contains("interpolation") == false)
        if source.contains("}b") {
            #expect(code.tokens.contains { $0.kind == .comment && source[$0.range].hasSuffix("}b") })
        }
    }

    @Test("A combining mark after punctuation cannot hide an interpolation boundary", arguments: [
        ("swift", "\"\\(a)\u{1F3FB}tail \\(b)\""),
        ("js", "`${a}\u{1F3FB}tail ${b}`"),
        ("py", "f\"{a}\u{1F3FB}tail {b}\""),
        ("swift", "\"total \u{600}\\(a)tail \\(b)\""),
        ("js", "`total \u{600}${a}tail ${b}`"),
        ("py", "f\"total \u{600}{a}tail {b}\""),
        ("js", "`\u{301}${a}\u{301}tail ${b}`"),
        ("ts", "`${a}\u{fe0f}tail ${b}`"),
        ("tsx", "`${a}\u{200d}tail ${b}`"),
        ("jsx", "`${a}\u{301}tail ${b}`"),
        ("py", "f\"\u{301}{a}\u{301}tail {b}\""),
        ("dart", "'\u{301}${a}\u{301}tail $b'"),
        ("kotlin", "\"\u{301}${a}\u{301}tail $b\""),
        ("scala", "s\"${a}\u{301}tail $b\""),
        ("rb", "\"#{a}\u{301}tail #{b}\""),
        ("c#", "$\"{a}\u{301}tail {b}\""),
        ("swift", "\"\\(a)\u{301}tail \\(b)\"")
    ])
    func combiningMarks(language: String, literal: String) throws {
        let source = literal + "\n99"
        let code = try SyntaxHighlighter().highlight(source, languageIdentifier: language)
        code.validateRanges()
        for name in ["a", "b"] {
            #expect(code.tokens.contains { source[$0.range] == name && $0.scopes.contains("interpolation") })
        }
        let tail = try #require(code.tokens.first { source[$0.range].contains("tail") })
        #expect(tail.kind == .string)
        #expect(!tail.scopes.contains("interpolation"))
        #expect(code.tokens.last?.kind == .number)
        #expect(code.tokens.last?.scopes.contains("interpolation") == false)

        let attributed = AttributedStringSyntaxRenderer().render(code, theme: .xcode, variant: .dark)
        #expect(String(attributed.characters).utf8.elementsEqual(source.utf8))
        let html = HTMLSyntaxRenderer().render(code, theme: .xcode, variant: .dark)
        #expect(renderedText(html).utf8.elementsEqual(source.utf8))
    }

    @Test("Both renderers style embedded code and preserve every source byte", arguments: [
        ("js", "`é <&> ${sum(42)} fin`"),
        ("ts", "`é <&> ${sum(42)} fin`"),
        ("jsx", "<p>{`é <&> ${sum(42)} fin`}</p>"),
        ("tsx", "<p>{`é <&> ${sum(42)} fin`}</p>"),
        ("html", "<script>const x = `é <&> ${sum(42)} fin`;</script>"),
        ("c#", #"$"é <&> {Sum(42)} fin""#),
        ("dart", #""é <&> ${sum(42)} fin""#),
        ("kotlin", #""é <&> ${sum(42)} fin""#),
        ("scala", #"s"é <&> ${sum(42)} fin""#),
        ("py", #"f"é <&> {sum(42)} fin""#),
        ("rb", ##""é <&> #{sum(42)} fin""##),
        ("php", #""é <&> {$items[42]} fin""#),
        ("ps1", #""é <&> $(42 + 1) fin""#),
        ("sh", #""é <&> $((42 + 1)) fin""#),
        ("swift", #""é <&> \(sum(42)) fin""#)
    ])
    func renderers(language: String, source: String) throws {
        let code = try SyntaxHighlighter().highlight(source, languageIdentifier: language)
        code.validateRanges()
        let number = try #require(code.tokens.first { source[$0.range] == "42" })
        #expect(number.kind == .number)
        #expect(number.scopes.suffix(2) == ["interpolation", "number"])
        let tail = try #require(code.tokens.first { source[$0.range].contains(" fin") })
        #expect(tail.kind == .string)
        #expect(!tail.scopes.contains("interpolation"))

        let theme = SyntaxTheme.xcode
        let palette = theme.palette(for: .light)
        let attributed = AttributedStringSyntaxRenderer().render(code, theme: theme, variant: .light)
        #expect(String(attributed.characters).utf8.elementsEqual(source.utf8))
        let digits = try #require(Range(number.range, in: attributed))
        let literal = try #require(Range(tail.range, in: attributed))
        #expect(attributed[digits].foregroundColor == palette.style(for: .number).swiftUIColor)
        #expect(attributed[literal].foregroundColor == palette.style(for: .string).swiftUIColor)

        let html = HTMLSyntaxRenderer().render(code, theme: theme, variant: .light)
        let context = language == "html" ? "source.javascript interpolation" : "interpolation"
        #expect(html.contains(#"<span class="token number" data-scope="\#(context)">42</span>"#))
        #expect(html.contains("é &lt;&amp;&gt;"))
        #expect(renderedText(html).utf8.elementsEqual(source.utf8))
    }

    private func renderedText(_ html: String) -> String {
        // A combining mark can be the first scalar following a tag or entity.
        let markup = /<\/?(?:pre|code|span)\b[^>]*>|&(?:quot|#39|amp|lt|gt);/.matchingSemantics(.unicodeScalar)
        let entities = ["&quot;": "\"", "&#39;": "'", "&amp;": "&", "&lt;": "<", "&gt;": ">"]
        return html.replacing(markup) { entities[String($0.output)] ?? "" }
    }

    @Test("Only nested expressions inherit both interpolation scopes", arguments: [
        ("js", "`a${`b${call(42)}c`}d`"),
        ("ts", "`a${`b${call(42)}c`}d`"),
        ("jsx", "`a${`b${call(42)}c`}d`"),
        ("tsx", "`a${`b${call(42)}c`}d`"),
        ("c#", #"$"a{$"b{call(42)}c"}d""#),
        ("dart", #""a${"b${call(42)}c"}d""#),
        ("kotlin", #""a${"b${call(42)}c"}d""#),
        ("scala", #"s"a${s"b${call(42)}c"}d""#),
        ("py", #"f"a{f'b{call(42)}c'}d""#),
        ("rb", ##""a#{"b#{call(42)}c"}d""##),
        ("swift", #""a\("b\(call(42))c")d""#)
    ])
    func nestedScopes(language: String, literal: String) throws {
        let source = "\"e\u{301} 日本語\"\r\n" + literal + "\r\n99"
        let code = try SyntaxHighlighter().highlight(source, languageIdentifier: language)
        code.validateRanges()
        let scope = "source.\(code.language.rawValue)"
        let call = try #require(code.tokens.first { source[$0.range] == "call" })
        #expect(call.scopes == [scope, "interpolation", "interpolation", "function"])
        let inner = try #require(code.tokens.first { $0.kind == .string && source[$0.range].hasPrefix("c") })
        #expect(inner.scopes == [scope, "interpolation", "string"])
        let last = try #require(code.tokens.last)
        #expect(source[last.range] == "99")
        #expect(last.scopes == [scope, "number"])

        let html = HTMLSyntaxRenderer().render(code, theme: .xcode, variant: .dark)
        #expect(html.contains(#"data-scope="interpolation interpolation">call</span>"#))
        #expect(html.contains(#"<span class="token number">99</span>"#))
    }

    @Test("Deep literals bound scope growth and leave the next line outside the string", arguments: [
        ("js", "`${", "}`"), ("ts", "`${", "}`"), ("jsx", "`${", "}`"), ("tsx", "`${", "}`"),
        ("c#", #"$"{"#, #"}""#), ("dart", #""${"#, #"}""#), ("kotlin", #""${"#, #"}""#),
        ("scala", #"s"${"#, #"}""#), ("py", #"f"{"#, #"}""#), ("rb", ##""#{"##, #"}""#),
        ("php", #""{$items["#, #"]}""#), ("ps1", #""$("#, #")""#), ("sh", #""$("#, #")""#),
        ("swift", #""\("#, #")""#)
    ])
    func deepScopes(language: String, opening: String, closing: String) throws {
        let source = String(repeating: opening, count: 24) + "1" + String(repeating: closing, count: 24) + "\n99"
        let code = try SyntaxHighlighter().highlight(source, languageIdentifier: language)
        code.validateRanges()
        let depths = code.tokens.map { token in token.scopes.count { $0 == "interpolation" } }
        #expect(depths.max() == 16)
        let last = try #require(code.tokens.last)
        #expect(source[last.range] == "99")
        #expect(!last.scopes.contains("interpolation"))
    }
}
