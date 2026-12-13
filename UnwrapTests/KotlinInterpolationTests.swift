//
//  KotlinInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Kotlin string template expressions")
struct KotlinInterpolationTests {
    @Test("Adjacent names and expressions stop at their own boundaries")
    func adjacentTemplates() throws {
        try check(#""Hi, $café$_id2${files.count + 1}$name.txt".trim()"#, [
            token("\"Hi, ", .string, depth: 0), token("$", .operator), token("café", .identifier),
            token("$", .operator), token("_id2", .identifier), token("${", .operator),
            token("files", .identifier), token(".", .operator), token("count", .property),
            token("+", .operator), token("1", .number), token("}", .operator),
            token("$", .operator), token("name", .identifier), token(".txt\"", .string, depth: 0),
            token(".", .operator, depth: 0), token("trim", .function, depth: 0)
        ])
    }

    @Test("Shorthand names leave superscripts and Roman numerals in the literal")
    func shorthandCategories() throws {
        try check(#""$m² $Ⅳ $nⅣ""#, [
            token("\"", .string, depth: 0), token("$", .operator), token("m", .identifier),
            token("² $Ⅳ ", .string, depth: 0), token("$", .operator), token("n", .identifier),
            token("Ⅳ\"", .string, depth: 0)
        ])
        try check("\"$٢ $cafe\u{301}٢½\"", [
            token("\"$٢ ", .string, depth: 0), token("$", .operator),
            token("cafe", .identifier), token("\u{301}٢½\"", .string, depth: 0)
        ])
        try check("\"$हिंदी $café\"", [
            token("\"", .string, depth: 0), token("$", .operator), token("ह", .identifier),
            token("िंदी ", .string, depth: 0), token("$", .operator), token("café", .identifier), token("\"", .string, depth: 0)
        ])
    }

    @Test("Each nested template adds exactly one interpolation scope")
    func nestedTemplates() throws {
        try check(#""a ${items.map { "$it=${format(2)}" }.joinToString()} b""#, [
            token("\"a ", .string, depth: 0), token("${", .operator), token("items", .identifier),
            token(".", .operator), token("map", .function), token("\"", .string),
            token("$", .operator, depth: 2), token("it", .identifier, depth: 2), token("=", .string),
            token("${", .operator, depth: 2), token("format", .function, depth: 2), token("2", .number, depth: 2),
            token("}", .operator, depth: 2), token("\"", .string), token(".", .operator),
            token("joinToString", .function), token("}", .operator), token(" b\"", .string, depth: 0)
        ])
    }

    @Test("Quotes and braces inside comments, strings and characters stay inside the expression")
    func nestedDelimiters() throws {
        try check("\"${read(/* } /* nested */ \" */ '}', // }\r\n \"}\")}!\"", [
            token("\"", .string, depth: 0), token("${", .operator), token("read", .function),
            token("/* } /* nested */ \" */", .comment), token("'}'", .string), token("// }", .comment),
            token("\"}\"", .string), token("}", .operator), token("!\"", .string, depth: 0)
        ])
    }

    @Test("Simple templates support escaped names and special references")
    func escapedName() throws {
        try check(#""$`a}b` $this""#, [
            token("\"", .string, depth: 0), token("$", .operator), token("`a}b`", .identifier),
            token(" ", .string, depth: 0), token("$", .operator), token("this", .keyword), token("\"", .string, depth: 0)
        ])
    }

    @Test("A backslash escapes a dollar in a regular string, while a raw string preserves both")
    func escapes() throws {
        try check(#""\$name \${literal} \\$real""#, [
            token(#""\$name \${literal} \\"#, .string, depth: 0), token("$", .operator), token("real", .identifier), token("\"", .string, depth: 0)
        ])
        try check("\"\"\"\\$name\r\n${'$'}5\"\"\"", [
            token("\"\"\"\\", .string, depth: 0), token("$", .operator), token("name", .identifier),
            token("\r\n", .string, depth: 0), token("${", .operator), token("'$'", .string),
            token("}", .operator), token("5\"\"\"", .string, depth: 0)
        ])
    }

    @Test("Extra dollar signs stay literal before a multi-dollar interpolation")
    func multiDollar() throws {
        try check(#"$$"""$schema ${nope} $$$name $${read(3)}""""#, [
            token("$$\"\"\"$schema ${nope} $", .string, depth: 0), token("$$", .operator), token("name", .identifier),
            token(" ", .string, depth: 0), token("$${", .operator), token("read", .function),
            token("3", .number), token("}", .operator), token("\"\"\"", .string, depth: 0)
        ])
        try check(#"$$$"$single $${ignored} $$$${1}""#, [
            token("$$$\"$single $${ignored} $", .string, depth: 0), token("$$${", .operator), token("1", .number),
            token("}", .operator), token("\"", .string, depth: 0)
        ])
    }

    @Test("A nested template uses its own dollar threshold")
    func mixedThresholds() throws {
        try check(#"$$"outer $${"inner $name"} done""#, [
            token("$$\"outer ", .string, depth: 0), token("$${", .operator), token("\"inner ", .string),
            token("$", .operator, depth: 2), token("name", .identifier, depth: 2), token("\"", .string),
            token("}", .operator), token(" done\"", .string, depth: 0)
        ])
    }

    @Test("Unfinished templates keep available code without inventing delimiters")
    func partialTemplates() throws {
        try check("\"prefix ${run(42", [
            token("\"prefix ", .string, depth: 0), token("${", .operator), token("run", .function), token("42", .number)
        ])
        try check("\"${name\r\nval ok = true", [
            token("\"", .string, depth: 0), token("${", .operator), token("name", .identifier),
            token("val", .keyword, depth: 0), token("ok", .identifier, depth: 0), token("=", .operator, depth: 0), token("true", .boolean, depth: 0)
        ])
        try check("\"$unfinished", [token("\"", .string, depth: 0), token("$", .operator), token("unfinished", .identifier)])
    }

    @Test("Non-interpolating dollar signs stay in the original literal", arguments: [
        "'$'", #""$5 $- $$$""#, #""\$name \${notCode}""#, #"$$"""$schema ${price}""""#, "\"trailing $"
    ])
    func literalDollars(_ literal: String) throws {
        try check(literal, [token(literal, .string, depth: 0)])
    }

    private func token(_ text: String, _ kind: SyntaxTokenKind, depth: Int = 1) -> (String, [String]) {
        (text, ["source.kotlin"] + Array(repeating: "interpolation", count: depth) + [kind.rawValue])
    }

    private func check(_ source: String, _ expected: [(String, [String])], sourceLocation: SourceLocation = #_sourceLocation) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.kotlin)
        #expect(result.tokens.map { String(source[$0.range]) } == expected.map(\.0), sourceLocation: sourceLocation)
        for (token, expectation) in zip(result.tokens, expected) {
            let (text, scopes) = expectation
            #expect(token.kind.rawValue == scopes.last, "Incorrect kind for \(text)", sourceLocation: sourceLocation)
            #expect(token.scopes == scopes, "Incorrect scopes for \(text)", sourceLocation: sourceLocation)
        }
    }
}
