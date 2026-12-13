//
//  HTMLSyntaxRendererTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("HTML syntax export")
struct HTMLSyntaxRendererTests {
    @Test("Code blocks and tokens use classes without inline styles", arguments: SyntaxLanguage.bundled)
    func classBasedHTML(language: SyntaxLanguage) throws {
        let code = try SyntaxHighlighter().highlight("let a = 1 + 1", language: language)
        let html = HTMLSyntaxRenderer().render(code, theme: .github, variant: .light)
        #expect(!html.contains("style="))
        #expect(!html.contains("<style"))
        #expect(html.contains(#"class="unwrap-code""#))
        #expect(html.contains("<code class=\"language-\(language.rawValue)\">"))
        for token in code.tokens {
            #expect(html.contains("<span class=\"token \(token.kind.rawValue)\""))
        }
    }

    @Test("Only horizontally scrolling blocks need a keyboard tab stop")
    func keyboardScrolling() throws {
        let code = try SyntaxHighlighter().highlight("let value = 42", language: .swift)
        let renderer = HTMLSyntaxRenderer()
        let scrolling = renderer.render(code, theme: .github, variant: .dark)
        let wrapped = renderer.render(code, theme: .github, variant: .dark, options: .init(lineWrapping: .enabled))
        #expect(scrolling.contains(#"tabindex="0""#))
        #expect(!wrapped.contains("tabindex"))
        #expect(wrapped.contains(#"class="unwrap-code unwrap-wrap""#))
        #expect(!wrapped.contains("style="))
    }

    @Test("HTML distinguishes a number in an interpolation from an ordinary number")
    func interpolation() throws {
        let code = try SyntaxHighlighter().highlight(#"let s = "Total: \(sum(42))" + f(42)"#, language: .swift)
        let html = HTMLSyntaxRenderer().render(code, theme: .xcode, variant: .light)
        #expect(html.contains(#"<span class="token number" data-scope="interpolation">42</span>"#))
        #expect(html.contains(#"<span class="token number">42</span>"#))
    }

    @Test("Embedded JavaScript and CSS retain their own language contexts")
    func nestedLanguages() throws {
        let source = "<script>let n = `value ${42}`</script><style>h1{color:red;}</style>"
        let code = try SyntaxHighlighter().highlight(source, language: .markup)
        let html = HTMLSyntaxRenderer().render(code, theme: .xcode, variant: .dark)
        #expect(html.contains(#"class="token keyword" data-scope="source.javascript">let</span>"#))
        #expect(html.contains(#"class="token number" data-scope="source.javascript interpolation">42</span>"#))
        #expect(html.contains(#"class="token property" data-scope="source.css">color</span>"#))
    }

    @Test("Nested interpolation keeps the context of each expression")
    func nestedInterpolation() throws {
        let source = #""a \(format(1, "b \(2)"))" + f(3)"#
        let code = try SyntaxHighlighter().highlight(source, language: .swift)
        let html = HTMLSyntaxRenderer().render(code, theme: .github, variant: .light)
        #expect(html.contains(#"data-scope="interpolation">1</span>"#))
        #expect(html.contains(#"data-scope="interpolation interpolation">2</span>"#))
        #expect(html.contains(#"<span class="token number">3</span>"#))
    }

    @Test("Custom context names cannot introduce markup or attributes")
    func escapingContext() {
        let source = "a"
        let token = SyntaxToken(
            kind: .variable,
            range: source.startIndex..<source.endIndex,
            scopes: ["source.swift", "custom\"><b>&", "variable"]
        )
        let code = HighlightedCode(source: source, language: .swift, tokens: [token])
        let html = HTMLSyntaxRenderer().render(code, theme: .xcode, variant: .light)
        #expect(html.contains(#"data-scope="custom&quot;&gt;&lt;b&gt;&amp;""#))
        #expect(!html.contains("<b>"))
    }

    @Test("Whitespace in a custom language identifier cannot add unrelated CSS classes")
    func customLanguageClass() {
        let language = SyntaxLanguage(rawValue: "Demo language\t\tmore\r\nhidden")
        let code = HighlightedCode(source: "hello", language: language, tokens: [])
        let html = HTMLSyntaxRenderer().render(code, theme: .xcode, variant: .light)
        #expect(html.contains(#"<code class="language-demo-language-more-hidden">hello</code>"#))
    }

    @Test("One deterministic stylesheet covers every built-in theme, variant and token kind")
    func stylesheetCoverage() {
        let renderer = HTMLSyntaxRenderer()
        let css = renderer.stylesheet()
        #expect(css == renderer.stylesheet(for: SyntaxTheme.builtIn))

        for theme in SyntaxTheme.builtIn {
            for variant in SyntaxThemeVariant.allCases {
                let palette = theme.palette(for: variant)
                let selector = "pre.unwrap-code[data-theme=\"\(theme.id)\"][data-variant=\"\(variant.rawValue)\"]"
                #expect(css.contains("\(selector) { background-color: \(palette.backgroundColor.cssHex); color: \(palette.foregroundColor.cssHex); }"))
                for kind in SyntaxTokenKind.allCases {
                    let style = palette.style(for: kind)
                    let rule = ":where(\(selector) > code) > .token.\(kind.rawValue) { color: \(style.foregroundColor.cssHex);"
                    #expect(css.contains(rule))
                }
            }
        }
    }

    @Test("CSS preserves custom style traits, background, foreground and fallback opacity")
    func customStyles() {
        let style = SyntaxTextStyle(foregroundColor: .rgb(10, 20, 30, alpha: 0.5), isBold: true, isItalic: true, isUnderlined: true)
        let palette = SyntaxThemePalette(
            backgroundColor: .rgb(0, 255, 0, alpha: 0.4),
            foregroundColor: .rgb(255, 255, 255, alpha: 0.75),
            styles: [.keyword: style]
        )
        let dark = SyntaxThemePalette(
            backgroundColor: .rgb(0, 0, 0, alpha: 0),
            foregroundColor: .rgb(255, 255, 255),
            styles: [:]
        )
        let theme = SyntaxTheme(id: "custom", name: "Custom", light: palette, dark: dark)
        let css = HTMLSyntaxRenderer().stylesheet(for: [theme])
        #expect(css.contains("background-color: #00FF0066; color: #FFFFFFBF;"))
        #expect(css.contains("background-color: #00000000; color: #FFFFFF;"))
        #expect(css.contains(".token.keyword { color: #0A141E80; font-weight: 700; font-style: italic; text-decoration: underline; }"))
        #expect(css.contains(".token.identifier { color: #FFFFFFBF; }"))
    }

    @Test("HTML attributes and CSS selectors escape custom theme names independently")
    func customThemeID() throws {
        let id = "x\"\\\r\n</style>\r&"
        let theme = SyntaxTheme(id: id, name: "Custom", light: SyntaxTheme.xcode.light, dark: SyntaxTheme.xcode.dark)
        let code = try SyntaxHighlighter().highlight("let n = 42", language: .swift)
        let renderer = HTMLSyntaxRenderer()
        let html = renderer.render(code, theme: theme, variant: .dark)
        let css = renderer.stylesheet(for: [theme])
        #expect(html.contains("data-theme=\"x&quot;\\\r\n&lt;/style&gt;\r&amp;\""))
        #expect(css.contains(#"[data-theme="x\22 \5c \a \3c \2f style\3e \a \26 "]"#))
        #expect(!css.contains("</style>"))
    }
}
