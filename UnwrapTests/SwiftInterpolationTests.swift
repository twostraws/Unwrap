//
//  SwiftInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Swift interpolation boundaries")
struct SwiftInterpolationTests {
    @Test("Division after a forced unwrap stays inside the interpolation", arguments: [
        #""\(amount!/2)/day""#,
        #""\(read()!/2)/day""#,
        #""\(items[0]!/2)/day""#,
        #""\(amount!/2/3)/day""#
    ])
    func compactDivision(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("!", .operator, depth: 1, in: code)
        try expectToken("/", .operator, depth: 1, in: code)
        try expectToken("2", .number, depth: 1, in: code)
        try expectToken(")", .operator, depth: 1, in: code)
        try expectToken("/day\"", .string, in: code)
        #expect(!code.tokens.contains { $0.kind == .regex })
    }

    @Test("An unmatched closing parenthesis ends interpolation even after an unapplied operator")
    func slashOperator() throws {
        let source = #""\(items.reduce(1, /))/day""#
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("/", .operator, depth: 1, in: code)
        try expectToken("/day\"", .string, in: code)
    }

    @Test("A closing parenthesis in a character class, escape or capture belongs to the regex")
    func regexParentheses() throws {
        let source = #""\(matches(/(one)[)]\)/))/day""#
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken(#"/(one)[)]\)/"#, .regex, depth: 1, in: code)
        try expectToken("/day\"", .string, in: code)
    }

    @Test("Punctuation inside backticks belongs to the identifier", arguments: [
        "`value)name`", "`value(name`", "`value\"name`", "`a // b`", "`a /* b`", "`a #/ b`", "`class`"
    ])
    func rawIdentifier(_ identifier: String) throws {
        let source = "let out = \"before \\(\(identifier) + 4) after\"\nlet resumed = 419"
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("\"before ", .string, in: result)
        try expectToken(identifier, .identifier, depth: 1, in: result)
        try expectToken("+", .operator, depth: 1, in: result)
        try expectToken("4", .number, depth: 1, in: result)
        try expectToken(")", .operator, depth: 1, in: result)
        try expectToken(" after\"", .string, in: result)
        try expectToken("resumed", .identifier, in: result)
        try expectToken("419", .number, in: result)
    }

    @Test("Nested and adjacent interpolations resume after a raw identifier")
    func nestedAndAdjacent() throws {
        let source = #"""
        let out = "before \("inner \(`a // b` + 2) end")\(next(3)) after"
        """#
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("`a // b`", .identifier, depth: 2, in: result)
        try expectToken("2", .number, depth: 2, in: result)
        try expectToken(" end\"", .string, depth: 1, in: result)
        try expectToken("next", .function, depth: 1, in: result)
        try expectToken("3", .number, depth: 1, in: result)
        try expectToken(" after\"", .string, in: result)
    }

    @Test("A raw multiline string distinguishes literal and interpolated backticks")
    func rawMultiline() throws {
        let source = ##"""
        let out = #"""
        \(`literal`)
        \#(`value)name` + 4) after
        """#
        """##
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("#\"\"\"\n\\(`literal`)\n", .string, in: result)
        try expectToken("\\#(", .operator, depth: 1, in: result)
        try expectToken("`value)name`", .identifier, depth: 1, in: result)
        try expectToken("4", .number, depth: 1, in: result)
        try expectToken(" after\n\"\"\"#", .string, in: result)
    }

    @Test("An unfinished raw identifier stops at the line break")
    func incompleteIdentifier() throws {
        let source = "let out = \"before \\(`unfinished)\r\nlet resumed = 419"
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("`unfinished)", .identifier, depth: 1, in: result)
        try expectToken("resumed", .identifier, in: result)
        try expectToken("419", .number, in: result)
    }

    @Test("A raw identifier cannot close a trailing closure in a condition")
    func braceLookahead() throws {
        let source = "if values.contains { $0 == `score}now` } { print(1) }"
        try HighlightingCase(source, ["contains": .function, "`score}now`": .identifier, "print": .function]).check(.swift)
    }

    @Test("Unicode separators remain literal text inside Swift strings", arguments: ["\u{2028}", "\u{2029}", "\u{85}"])
    func unicodeSeparators(_ separator: String) throws {
        let source = "let out = \"start\(separator)here \\(letter) done\""
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("\"start\(separator)here ", .string, in: result)
        try expectToken("letter", .identifier, depth: 1, in: result)
        try expectToken(" done\"", .string, in: result)
    }

    @Test("A Unicode separator cannot expose parentheses in a nested string or line comment")
    func nestedSeparators() throws {
        let source = "let out = \"\"\"\n\\(\"a\u{2028})b\" + // keep\u{2029})\nname) done\n\"\"\""
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("\"a\u{2028})b\"", .string, depth: 1, in: result)
        try expectToken("// keep\u{2029})", .comment, depth: 1, in: result)
        try expectToken("name", .identifier, depth: 1, in: result)
        try expectToken(" done\n\"\"\"", .string, in: result)
    }

    @Test("An unfinished string at a physical line ending leaves the following statement outside", arguments: ["\r", "\n", "\r\n"])
    func physicalNewlines(_ newline: String) throws {
        let source = "let out = \"start \\(letter) done\(newline)let resumed = 419"
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("letter", .identifier, depth: 1, in: result)
        try expectToken(" done", .string, in: result)
        try expectToken("resumed", .identifier, in: result)
    }

    @Test("A missing parenthesis before the outer quote leaves the next statement available", arguments: [
        ("", false), ("#", false), ("", true), ("#", true)
    ])
    func missingParenthesis(hashes: String, multiline: Bool) throws {
        let quotes = multiline ? "\"\"\"" : "\""
        let newline = multiline ? "\n" : ""
        let ending = multiline ? "\n" : "; "
        let literal = "\(hashes)\(quotes)\(newline)partial \\\(hashes)(value\(newline)\(quotes)\(hashes)"
        let source = "let out = " + literal + ending + "let resumed = 419"
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("value", .identifier, depth: 1, in: result)
        try expectToken(quotes + hashes, .string, in: result)
        try expectToken("resumed", .identifier, in: result)
        try expectToken("419", .number, in: result)
    }

    @Test("Nested multiline operands can begin with the same quotes as their enclosing string", arguments: ["", "#"])
    func nestedMultilineOperand(_ hashes: String) throws {
        let start = hashes + "\"\"\"\n"
        let end = "\n\"\"\"" + hashes
        let opener = "\\" + hashes + "("
        let nested = start + "nested " + opener + "deep)" + end
        let source = start + "outer " + opener + "value +\n" + nested + "\n) done" + end
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken(start + "nested ", .string, depth: 1, in: result)
        try expectToken("deep", .identifier, depth: 2, in: result)
        try expectToken(" done" + end, .string, in: result)
    }

    @Test("An apparent statement separator can be part of a nested string")
    func nestedSemicolon() throws {
        let source = #""before \(value + "; suffix") after""#
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        try expectToken("\"; suffix\"", .string, depth: 1, in: result)
        try expectToken(" after\"", .string, in: result)
    }

    private func expectToken(_ text: String, _ kind: SyntaxTokenKind, depth: Int = 0, in result: HighlightedCode) throws {
        let token = try #require(result.tokens.first { result.source[$0.range] == text })
        #expect(token.kind == kind)
        #expect(token.scopes == ["source.swift"] + Array(repeating: "interpolation", count: depth) + [kind.rawValue])
    }
}
