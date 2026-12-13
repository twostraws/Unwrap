//
//  DelimiterAdversarialTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Delimiters adjacent to Unicode marks")
struct DelimiterAdversarialTests {
    @Test("JSX angles separate from adjacent marks without leaking tag context", arguments: [
        SyntaxLanguage.jsx, .tsx
    ], ["\u{1F3FD}", "\u{FE0F}", "\u{200D}", "\u{301}", "text\u{600}"])
    func jsxAngles(_ language: SyntaxLanguage, _ text: String) throws {
        let source = "const view = <span>\(text)</span>;\nconst tail = 1;"
        let code = try HighlightingCase(source, [:]).highlighted(language)
        #expect(code.tokens.filter { source[$0.range] == "span" }.map(\.kind) == [.tag, .tag])
        #expect(code.tokens.filter { source[$0.range] == "const" }.map(\.kind) == [.keyword, .keyword])
        #expect(try code.tokenKind(for: "tail") == .identifier)
    }

    @Test("PHP closing tags remain visible next to a combining scalar")
    func phpAngles() throws {
        let source = "<?php echo 1; ?>\u{301} outside <?php return 2;"
        let code = try HighlightingCase(source, [:]).highlighted(.php)
        #expect(try code.tokenKind(for: "?>") == .tag)
        #expect(try code.tokenKind(for: "outside") == .plain)
        #expect(try code.tokenKind(for: "return") == .keyword)
    }

    @Test("A keycap is neither a heading nor a list marker", arguments: [
        "#\u{FE0F}\u{20E3} Hashtags\nText", "*\u{FE0F}\u{20E3} Starred\n    # not code",
        "-\u{301} text\n    # not code"
    ])
    func markdownSeparators(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.markdown)
        #expect(code.tokens.isEmpty)
    }

    @Test("Combining scalars after a YAML indicator are not whitespace", arguments: [
        "tone:\u{1F3FD}", "name:\u{301}value", "-\u{FE0F}item"
    ])
    func yamlSeparators(_ source: String) throws {
        try HighlightingCase(source, [source: .string]).check(.yaml)
    }

    @Test("A block comment cannot swallow the next statement", arguments: [
        SyntaxLanguage.c, .cpp, .cSharp, .css, .dart, .go, .java, .javascript, .jsx, .kotlin,
        .objectiveC, .php, .rust, .scala, .sql, .swift, .tsx, .typescript
    ])
    func blockComments(_ language: SyntaxLanguage) throws {
        for comment in ["/*\u{301} text */", "/* text \u{600}*/"] {
            try HighlightingCase(comment + " 42", [comment: .comment, "42": .number]).check(language)
        }
    }

    @Test("A combining mark after a line comment opener stays in the comment", arguments: [
        SyntaxLanguage.c, .cpp, .go, .java, .objectiveC, .rust, .lua, .sql
    ])
    func lineComments(_ language: SyntaxLanguage) throws {
        let marker = language == .lua || language == .sql ? "--" : "//"
        let comment = marker + "\u{301} text"
        try HighlightingCase(comment + "\r\n42", [comment: .comment, "42": .number]).check(language)
    }

    @Test("Combining and prepending marks stay inside a literal", arguments: [
        SyntaxLanguage.c, .cpp, .css, .go, .java, .lua, .objectiveC, .rust, .sql, .yaml, .json, .graphql
    ])
    func quotedStrings(_ language: SyntaxLanguage) throws {
        let quote = language == .sql ? "'" : "\""
        let literal = quote + "\u{301}a, b\u{600}" + quote
        let source = switch language {
        case .css: "a { font: \(literal); width: 42 }"
        case .sql: "SELECT \(literal), 42"
        default: "[\(literal), 42]"
        }
        try HighlightingCase(source, [literal: .string, "42": .number]).check(language)
    }

    @Test("Inline code retains both backticks and its contents")
    func markdown() throws {
        let code = "\u{60}\u{301}hello world\u{600}\u{60}"
        try HighlightingCase(code + " **tail**", [code: .code, "**tail**": .bold]).check(.markdown)
    }

    @Test("Marks within quoted attributes cannot create new attributes", arguments: ["html", "xml"])
    func markup(_ identifier: String) throws {
        let value = "\"\u{301}hello world\u{600}\""
        let source = "<a title=\(value)>x</a><b/>"
        let code = try SyntaxHighlighter().highlight(source, languageIdentifier: identifier)
        #expect(code.tokens.filter { $0.kind == .attribute }.map { String(source[$0.range]) } == ["title"])
        #expect(code.tokens.contains { $0.kind == .string && source[$0.range] == value })
        #expect(code.tokens.contains { $0.kind == .tag && source[$0.range] == "b" })
    }

    @Test("Embedded code starts right after the opening tag")
    func embeddedMarkup() throws {
        let source = "<script>\u{301}let n = 42;</script><style>a { content: \"\u{301}b\"; }</style>"
        try HighlightingCase(source, ["let": .keyword, "42": .number, "\"\u{301}b\"": .string]).check(.markup)
    }
}
