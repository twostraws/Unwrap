//
//  CSSHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("CSS highlighting")
struct CSSHighlightingRegressionTests {
    @Test("Selectors retain their prefixes inside compound and nested rules", arguments: [
        HighlightingCase("button.primary#save:hover::before { content: '' }", [
            "button": .selector, ".primary": .selector, "#save": .selector, ":hover": .selector,
            "::before": .selector, "content": .property, "''": .string
        ]),
        HighlightingCase("article:has(> img):not(.compact, #hidden) {}", [
            "article": .selector, ":has": .selector, ">": .operator, "img": .selector,
            ":not": .selector, ".compact": .selector, "#hidden": .selector
        ]),
        HighlightingCase(#"a[href^="https://"][data-mode=dark i] {}"#, [
            "href": .attribute, "^=": .operator, #""https://""#: .string,
            "data-mode": .attribute, "dark": .string, "i": .keyword
        ]),
        HighlightingCase(".card { &:focus-visible > * { outline: none } color: red }", [
            "&": .selector, ":focus-visible": .selector, "*": .selector, "outline": .property,
            "none": .builtin, "color": .property, "red": .builtin
        ]),
        HighlightingCase(".card { a:hover, .nested > #link { display: grid } }", [
            "a": .selector, ":hover": .selector, ".nested": .selector, "#link": .selector,
            "display": .property, "grid": .builtin
        ]),
        HighlightingCase("li:nth-child(2n + 1 of .item) {}", [
            ":nth-child": .selector, "2n": .number, "+": .operator, "1": .number,
            "of": .keyword, ".item": .selector
        ]),
        HighlightingCase("li:nth-child(2n+1 of .entry):nth-last-child(odd) {}", [
            ":nth-child": .selector, "2n": .number, "+1": .number, "of": .keyword,
            ".entry": .selector, ":nth-last-child": .selector, "odd": .keyword
        ]),
        HighlightingCase(#".sm\:block.w-1\/2 #\31 23 .café .面板 {}"#, [
            #".sm\:block"#: .selector, #".w-1\/2"#: .selector, #"#\31 23"#: .selector,
            ".café": .selector, ".面板": .selector
        ]),
        HighlightingCase("a:hover", ["a": .selector, ":hover": .selector]),
        HighlightingCase("main > .card:is(:hover, #pending", [
            "main": .selector, ".card": .selector, ":is": .selector, ":hover": .selector, "#pending": .selector
        ])
    ])
    func selectors(_ sample: HighlightingCase) throws {
        try sample.check(.css)
    }

    @Test("At-rules separate conditions and names from their nested selector lists", arguments: [
        HighlightingCase("@media only screen and (min-width: 48em) { #nav a:hover { color: #fff }}", [
            "@media": .directive, "only": .keyword, "screen": .builtin, "and": .keyword,
            "min-width": .property, "48em": .number, "#nav": .selector, "a": .selector,
            ":hover": .selector, "color": .property, "#fff": .number
        ]),
        HighlightingCase("@media (400px <= width) and (color) { article {} }", [
            "400px": .number, "<=": .operator, "width": .property, "and": .keyword,
            "color": .property, "article": .selector
        ]),
        HighlightingCase("@scope (.card) to (.body) { :scope > h1 {} }", [
            "@scope": .directive, ".card": .selector, "to": .keyword, ".body": .selector,
            ":scope": .selector, "h1": .selector
        ]),
        HighlightingCase("@font-face { unicode-range: U+00A0-00FF, u+4??, U+1F600; }", [
            "@font-face": .directive, "unicode-range": .property,
            "U+00A0-00FF": .number, "u+4??": .number, "U+1F600": .number
        ]),
        HighlightingCase("@container sidebar (width >= 500px) { .card { display: flex; } }", [
            "@container": .directive, "sidebar": .identifier, "width": .property,
            ">=": .operator, "500px": .number, ".card": .selector, "flex": .builtin
        ]),
        HighlightingCase("@supports (display:grid) and selector(:has(> img)) { .grid {} }", [
            "@supports": .directive, "display": .property, "grid": .builtin, "and": .keyword,
            "selector": .function, ":has": .selector, "img": .selector, ".grid": .selector
        ]),
        HighlightingCase("@layer base, theme; @layer theme { @media print { h1.title { margin: 0 }}}", [
            "@layer": .directive, "theme": .identifier, "print": .builtin, "h1": .selector,
            ".title": .selector, "margin": .property
        ]),
        HighlightingCase("@layer ui.buttons, site.theme; .buttons {}", [
            "ui.buttons": .identifier, "site.theme": .identifier, ".buttons": .selector
        ]),
        HighlightingCase("@keyframes spin { from { opacity: 0 } 50%, to { opacity: 1 }}", [
            "@keyframes": .directive, "spin": .identifier, "from": .keyword, "50%": .number,
            "to": .keyword, "opacity": .property
        ]),
        HighlightingCase("@property --tone { syntax: '<color>'; inherits: false; initial-value: #Ff08 }", [
            "@property": .directive, "--tone": .property, "syntax": .property, "'<color>'": .string,
            "inherits": .property, "false": .boolean, "initial-value": .property, "#Ff08": .number
        ]),
        HighlightingCase("@IMPORT url('theme.css') screen; body { margin: auto }", [
            "@IMPORT": .directive, "url": .function, "'theme.css'": .string,
            "screen": .builtin, "body": .selector, "margin": .property, "auto": .builtin
        ])
    ])
    func atRules(_ sample: HighlightingCase) throws {
        try sample.check(.css)
    }

    @Test("Declarations distinguish dimensions, operators, colors and variable references", arguments: [
        HighlightingCase(":root { --Accent: #0a84ff; --透明: #12345678 }", [
            ":root": .selector, "--Accent": .property, "#0a84ff": .number,
            "--透明": .property, "#12345678": .number
        ]),
        HighlightingCase("p { color: var(--theme, var(--fallback, #AbC)) !IMPORTANT }", [
            "color": .property, "var": .function, "--theme": .variable, "--fallback": .variable,
            "#AbC": .number, "!": .operator, "IMPORTANT": .keyword
        ]),
        HighlightingCase("h1 { margin: -12px +.5em -.25rem 10%; line-height: 1.2 }", [
            "-12px": .number, "+.5em": .number, "-.25rem": .number, "10%": .number,
            "line-height": .property, "1.2": .number
        ]),
        HighlightingCase("a { width: calc(100% - 2 * var(--gap) + .125vw) }", [
            "calc": .function, "100%": .number, "-": .operator, "*": .operator, "--gap": .variable,
            "+": .operator, ".125vw": .number
        ]),
        HighlightingCase("calc(100% - var(--gap))", [
            "calc": .function, "100%": .number, "-": .operator, "var": .function, "--gap": .variable
        ]),
        HighlightingCase("a::after { content: attr(data-label); cursor: default", [
            "::after": .selector, "attr": .function, "data-label": .attribute, "cursor": .property, "default": .builtin
        ]),
        HighlightingCase("div { background: linear-gradient(to right, #1234, var(--sky)) }", [
            "linear-gradient": .function, "to": .keyword, "right": .builtin, "#1234": .number, "--sky": .variable
        ]),
        HighlightingCase("a { transform: rotate(-1.2e-2turn); transition: all +3E2ms }", [
            "rotate": .function, "-1.2e-2turn": .number, "+3E2ms": .number
        ]),
        HighlightingCase("a { background: linear-gradient(90deg, ReBeccAPurple, currentColor, transparent) }", [
            "linear-gradient": .function, "90deg": .number, "ReBeccAPurple": .builtin,
            "currentColor": .builtin, "transparent": .builtin
        ]),
        HighlightingCase("a { color: color-mix(in oklab, #fff 30%, color(display-p3 1 0 0)) }", [
            "color-mix": .function, "in": .keyword, "oklab": .builtin, "#fff": .number,
            "30%": .number, "display-p3": .builtin
        ]),
        HighlightingCase("html { -webkit-user-select: NONE; border: 1px solid RED }", [
            "-webkit-user-select": .property, "NONE": .builtin, "1px": .number, "solid": .builtin, "RED": .builtin
        ]),
        HighlightingCase("button { color /* why */ : rgb(255 0 0 / 50%); opacity: .5", [
            "color": .property, "/* why */": .comment, "rgb": .function, "/": .operator,
            "50%": .number, "opacity": .property, ".5": .number
        ]),
        HighlightingCase("color:#ff00ff; --bg: var(--Accent);", [
            "color": .property, "#ff00ff": .number, "--bg": .property, "--Accent": .variable
        ])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.css)
    }

    @Test("Strings, comments and URLs shield their contents from CSS punctuation", arguments: [
        HighlightingCase("a { mask: url(../icons.svg#arrow); color: blue }", [
            "mask": .property, "url": .function, "../icons.svg#arrow": .string, "color": .property, "blue": .builtin
        ]),
        HighlightingCase("a { background: URL( data:image/png;base64,abcd== ); padding: 2px }", [
            "URL": .function, "data:image/png;base64,abcd==": .string, "padding": .property, "2px": .number
        ]),
        HighlightingCase(#"a { src: url(font\).woff2) format("woff2") }"#, [
            #"font\).woff2"#: .string, "format": .function, #""woff2""#: .string
        ]),
        HighlightingCase(##".x::after { content: "};\"#fff"; /* a { */ color: lime }"##, [
            "::after": .selector, ##""};\"#fff""##: .string, "/* a { */": .comment, "color": .property, "lime": .builtin
        ]),
        HighlightingCase("h2 { content: 'a\\\r\nb';\r\ncolor: #ABC; /* unfinished", [
            "'a\\\r\nb'": .string, "color": .property, "#ABC": .number, "/* unfinished": .comment
        ]),
        HighlightingCase("h3 { content: 'bad\r\n; color: #abc }", [
            "'bad": .string, "color": .property, "#abc": .number
        ])
    ])
    func literals(_ sample: HighlightingCase) throws {
        try sample.check(.css)
    }

    @Test("Identical text changes meaning between a selector, a declaration and a use")
    func context() throws {
        let source = "#abc { --tone: #abc; color: var(--tone) }"
        let result = try HighlightingCase(source, [:]).highlighted(.css)
        #expect(result.tokens.filter { source[$0.range] == "#abc" }.map(\.kind) == [.selector, .number])
        #expect(result.tokens.filter { source[$0.range] == "--tone" }.map(\.kind) == [.property, .variable])
    }
}
