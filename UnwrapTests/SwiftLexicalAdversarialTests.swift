//
//  SwiftLexicalAdversarialTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Swift lexical boundaries")
struct SwiftLexicalAdversarialTests {
    @Test("Commas in generic constraints do not introduce argument labels", arguments: [
        "func f<A: P, B: Q>() {}",
        "func f<A, B /* second */ : Q, C: R>() {}",
        "struct Pair<A: Sequence<Int>,\n B: Collection> {}",
        "typealias Pair<A: P, B: Q> = (A, B)",
        "func f<A, B>() where A: P, B: Q {}",
        "consume({ func nested<A: P, B: Q>(_ value: B) {} })",
        "func f<A: P, B:"
    ])
    func constrainedParameters(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        let parameters = code.tokens.filter { source[$0.range] == "B" }
        #expect(!parameters.isEmpty)
        #expect(parameters.allSatisfy { $0.scopes == ["source.swift", "className"] })
    }

    @Test("Capitalized labels after a comma keep their role", arguments: [
        "f(A: 1, B: 2)", "func f(A: Int, B: Int) {}", "let pair = (A: 1, B: 2)",
        "consume({ func nested<A: P, T: Q>() {} }, B: 2)"
    ])
    func capitalizedLabels(_ source: String) throws {
        try HighlightingCase(source, ["B": .identifier]).check(.swift)
    }

    @Test("Contextual keywords take punctuation, modifiers and accessor effects", arguments: [
        HighlightingCase("let values = await [a, b]", ["await": .keyword]),
        HighlightingCase("let values = await[a, b]", ["await": .keyword]),
        HighlightingCase("let result = yield + 1", ["yield": .identifier]),
        HighlightingCase("let result = yield & mask", ["yield": .identifier]),
        HighlightingCase("let flag = await !isReady", ["await": .keyword]),
        HighlightingCase("return await .init()", ["await": .keyword]),
        HighlightingCase("yield &storage", ["yield": .keyword]),
        HighlightingCase("var value: Int { get async }", ["async": .keyword]),
        HighlightingCase("nonisolated(nonsending) func run() {}", ["nonsending": .keyword]),
        HighlightingCase("unowned(safe) var owner: Owner", ["safe": .keyword]),
        HighlightingCase("let f: @isolated(any) () -> Void", ["any": .keyword]),
        HighlightingCase("precedencegroup P { higherThan: A\nlowerThan: B }", ["higherThan": .keyword, "lowerThan": .keyword]),
        HighlightingCase("print(yield[0])", ["yield": .identifier]),
        HighlightingCase("func yield() {}; widget.await()", ["yield": .function, "await": .function]),
        HighlightingCase("send(higherThan: value, lowerThan: next)", ["higherThan": .identifier, "lowerThan": .identifier]),
        HighlightingCase("func f() { foo(safe, any, nonsending) }", ["safe": .identifier, "any": .identifier, "nonsending": .identifier])
    ])
    func contextualPunctuation(_ sample: HighlightingCase) throws {
        try sample.check(.swift)
    }

    @Test("Unfinished extended regexes stop at the physical line", arguments: [
        "let r = #/abc\nlet next = 42", "let r = ##/abc\\\r\nlet next = 42",
        "let r = #/abc\rlet next = 42", "print(\"Got \\(#/a)\")\nlet next = 42",
        "let r = #/abc\nlet next = 42 // /#", "let r = #/\nlet next = 42",
        "let r = ##/ \t\r\npartial\r\nlet next = 42"
    ])
    func unfinishedExtendedRegex(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        let pattern = try #require(code.tokens.first { $0.kind == .regex })
        let containsNewline = source[pattern.range].contains(where: \.isNewline)
        #expect(!containsNewline)
        let number = try #require(code.tokens.first { source[$0.range] == "42" })
        #expect(number.kind == .number)
        #expect(!number.scopes.contains("interpolation"))
    }

    @Test("Multiline extended regexes can start after horizontal whitespace", arguments: [
        "#/\n   one\n   two\n/#", "##/ \t\r\n  abc\r\n/##", "#/a\\/#b/#"
    ])
    func completeExtendedRegex(_ pattern: String) throws {
        try HighlightingCase("let r = \(pattern)\nlet x = 42", [pattern: .regex, "42": .number]).check(.swift)
    }

    @Test("An escaped slash cannot end an extended regex", arguments: [
        "#/a\\/#/*b/#", "##/a\\/##/*b/##", "#/a\\\\/#"
    ])
    func extendedRegex(_ literal: String) throws {
        let source = "let pattern = \(literal)\nlet sentinel = 321"
        try HighlightingCase(source, [literal: .regex, "sentinel": .identifier, "321": .number]).check(.swift)
    }

    @Test("A parenthesis inside a nested character class cannot end an expression", arguments: [
        "/[[a])]\"\"\"/", "/[[a])]/", "/[[a]\\])]/", "/[\\[)]/"
    ])
    func nestedRegexClasses(_ literal: String) throws {
        let source = "let pattern = \(literal)\nlet sentinel = 321"
        try HighlightingCase(source, [literal: .regex, "sentinel": .identifier, "321": .number]).check(.swift)
        let interpolated = "\"test \\(match(\(literal))) end\""
        try HighlightingCase(interpolated, [literal: .regex, " end\"": .string]).check(.swift)
    }

    @Test("A forced try can precede a regex, unlike a forced unwrap")
    func forcedTry() throws {
        let source = #"""
        let result = try! /abc/.firstMatch(in: "abc")
        let check = "match \(try! /[)]/.firstMatch(in: "abc") != nil) end"
        let quotient = entry! / 2 / 3
        let other = value.try!/2/3
        """#
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        #expect(code.tokens.contains { $0.kind == .string && source[$0.range] == " end\"" })
        #expect(code.tokens.contains { $0.kind == .identifier && source[$0.range] == "quotient" })
        let regexes = code.tokens.filter { $0.kind == .regex }
        #expect(regexes.map { String(source[$0.range]) } == ["/abc/", "/[)]/"])
        #expect(regexes.last?.scopes == ["source.swift", "interpolation", "regex"])
        #expect(code.tokens.count { $0.kind == .operator && source[$0.range] == "/" } == 4)
    }

    @Test("Prefix negation next to a regex remains a separate operator")
    func prefixNegation() throws {
        let source = #"let result = try !/abc/.firstMatch(in: "abc")!.output.isEmpty"#
        try HighlightingCase(source, [
            "!": .operator, "/abc/": .regex, "!.": .operator, "isEmpty": .property
        ]).check(.swift)
    }

    @Test("A regex may follow a custom prefix operator with no intervening space")
    func prefixOperatorBeforeRegex() throws {
        let source = """
        prefix operator ^^
        prefix func ^^ (pattern: Regex<Substring>) -> Int { 3 }
        let answer = ^^/abc/
        """
        try HighlightingCase(source, ["/abc/": .regex, "answer": .identifier]).check(.swift)
        try HighlightingCase("let answer = ^^/3", ["^^/": .operator, "3": .number]).check(.swift)
    }

    @Test("Division and comments cannot close a regex inside a prefix operator", arguments: [
        "^^/3 / 2", "^^/3 /* note */", "^^/3/* note */", "^^/3// note"
    ])
    func operatorEndingInSlash(_ expression: String) throws {
        let source = "let answer = \(expression)\nlet next = 42"
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        #expect(code.tokens.contains { $0.kind == .operator && source[$0.range] == "^^/" })
        #expect(!code.tokens.contains { $0.kind == .regex })
        #expect(code.tokens.contains { $0.kind == .comment } == expression.contains("note"))
        #expect(code.tokens.last?.kind == .number)
    }

    @Test("An escaped space is valid at the end of a regex")
    func escapedSpace() throws {
        let source = #"let result = try !/abc\ /.firstMatch(in: "abc ")!.output.isEmpty"#
        try HighlightingCase(source, [#"/abc\ /"#: .regex]).check(.swift)
    }

    @Test("Regex and comment lookalikes can also be Swift operators", arguments: [
        "!/", "+\u{301}", "*\u{301}", "-\u{301}", "<\u{301}", "÷\u{301}",
        "/\u{301}", "!\u{301}", "--\u{301}", "**\u{301}"
    ])
    func customOperators(_ symbol: String) throws {
        let source = """
        infix operator \(symbol)
        func \(symbol) (lhs: Int, rhs: Int) -> Int { lhs + rhs }
        let result = 6 \(symbol) 7
        """
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        let operators = code.tokens.filter { $0.kind == .operator && source[$0.range].utf8.elementsEqual(symbol.utf8) }
        #expect(operators.count == 3)
    }

    @Test("Comment and regex delimiters still separate from combining marks")
    func marksInLiterals() throws {
        let source = "/*\u{301}a*/ let pattern = /\u{301}b/ //\u{301}c"
        try HighlightingCase(source, [
            "/*\u{301}a*/": .comment, "/\u{301}b/": .regex, "//\u{301}c": .comment
        ]).check(.swift)
    }

    @Test("A legal identifier containing a keyword is still one name", arguments: [
        "let·class", "\u{1D11E}self", "\u{2118}value", "café\u{203F}price", "foo$bar",
        "music\u{1D11E}note", "\u{1F9D1}\u{200D}\u{1F4BB}", "value\u{200B}", "a\u{301}b"
    ])
    func identifierBoundaries(_ name: String) throws {
        let source = "let \(name) = 42\nprint(\"value \\(\(name))\")"
        let code = try HighlightingCase(source, [:]).highlighted(.swift)
        let names = code.tokens.filter { $0.kind == .identifier && source[$0.range].utf8.elementsEqual(name.utf8) }
        #expect(names.count == 2)
        #expect(names.last?.scopes == ["source.swift", "interpolation", "identifier"])
        #expect(code.tokens.count { $0.kind == .keyword } == 1)
    }
}
