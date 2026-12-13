//
//  CSharpInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("C# string interpolation")
struct CSharpInterpolationTests {
    @Test("Escaped braces surround adjacent expressions without leaking their scope")
    func adjacentExpressions() throws {
        let source = #"$"café {{{person.Name}{Read(42)}}}!"; return true;"#
        let result = try HighlightingCase(source, [:]).highlighted(.cSharp)
        #expect(result.tokens.map { String(source[$0.range]) } == [
            #"$"café {{"#, "{", "person", ".", "Name", "}", "{", "Read", "42", "}", #"}}!""#, "return", "true"
        ])
        #expect(result.tokens.map(\.kind) == [
            .string, .operator, .identifier, .operator, .property, .operator, .operator, .function, .number, .operator, .string, .keyword, .boolean
        ])
        for (index, token) in result.tokens.enumerated() {
            let scopes = (1...9).contains(index) ? ["source.csharp", "interpolation"] : ["source.csharp"]
            #expect(token.scopes == scopes + [token.kind.rawValue])
        }
    }

    @Test("Nested interpolations keep their own delimiter width and scope")
    func nestedLiterals() throws {
        let source = #"$@"path {Join($$"""{{Read("}}", 7)}}""", '}')} tail"; Save();"#
        let result = try HighlightingCase(source, [:]).highlighted(.cSharp)
        #expect(result.tokens.map { String(source[$0.range]) } == [
            #"$@"path "#, "{", "Join", #"$$""""#, "{{", "Read", #""}}""#, "7", "}}", #"""""#, "'}'", "}", #" tail""#, "Save"
        ])
        #expect(result.tokens.map { $0.scopes.count { $0 == "interpolation" } } == [
            0, 1, 1, 1, 2, 2, 2, 2, 2, 1, 1, 1, 0, 0
        ])
    }

    @Test("Alignment is a constant expression and format text stays literal", arguments: [
        HighlightingCase(#"$"{Get(id: 7),-12:N2} {time:HH:mm:ss}""#, [
            "Get": .function, "id": .identifier, "7": .number, "-": .operator, "12": .number, "N2": .string, "HH:mm:ss": .string
        ]),
        HighlightingCase(#"$"{(ok ? Sum(2) : 0),width + 1:000.0 'kg'}""#, [
            "Sum": .function, "0": .number, "width": .identifier, "+": .operator, "1": .number, ":": .operator, "000.0 'kg'": .string
        ]),
        HighlightingCase(#"@$"{dates[latest ? 0 : 1]:yyyy//MM//dd} {price:0.00 ""USD""}""#, [
            "1": .number, "yyyy//MM//dd": .string, "price": .identifier, #"0.00 ""USD"""#: .string
        ]),
        HighlightingCase(#"$"{cost:0.00 \"USD\"} {Tax(3)}""#, [
            #"0.00 \"USD\""#: .string, "Tax": .function, "3": .number
        ]),
        HighlightingCase(#"$$"""{{{price,-8:C2}}} {{count}}""""#, [
            #"$$"""{"#: .string, "{{": .operator, "8": .number, "C2": .string, "}}": .operator, "} ": .string, "count": .identifier
        ]),
        HighlightingCase(#"$"{item is { Age: > 18 }} {Next()}""#, [
            "is": .keyword, ">": .operator, "18": .number, "Next": .function
        ])
    ])
    func formatting(_ example: HighlightingCase) throws {
        try example.check(.cSharp)
    }

    @Test("Incomplete expressions highlight as far as the available input", arguments: [
        HighlightingCase(#"$"{Read(42"#, ["{": .operator, "Read": .function, "42": .number]),
        HighlightingCase(#"$"{Wrap($"nested {id"#, ["Wrap": .function, #"$"nested "#: .string, "id": .identifier]),
        HighlightingCase(#"$$"""{{total:0.00"#, ["{{": .operator, "total": .identifier, "0.00": .string]),
        HighlightingCase(#"$"{cost:N2"; return true;"#, ["N2": .string, "\"": .string, "return": .keyword, "true": .boolean]),
        HighlightingCase(#"$$"""{{count}"""; Save();"#, ["count": .identifier, "}": .operator, "\"\"\"": .string, "Save": .function])
    ])
    func unfinished(_ example: HighlightingCase) throws {
        try example.check(.cSharp)
    }

    @Test("A missing closing brace leaves the following declaration outside the interpolation", arguments: [
        #"$"start {42";"#, #"$"start {"#, #"$"start {42 +"#
    ])
    func missingBrace(_ unfinished: String) throws {
        let source = "var text = \(unfinished)\r\nint after = 973;"
        let result = try HighlightingCase(source, [:]).highlighted(.cSharp)
        let after = try #require(result.tokens.first { source[$0.range] == "int" })
        #expect(after.scopes == ["source.csharp", "builtin"])
        #expect(result.tokens.last?.scopes == ["source.csharp", "number"])
        if unfinished.hasSuffix(";") {
            let closing = try #require(result.tokens.first { source[$0.range] == "\"" })
            #expect(closing.scopes == ["source.csharp", "string"])
        }
    }

    @Test("An unfinished field initializer does not capture a subsequent method", arguments: [
        #"$"start {42";"#, #"$"start {42 +"#
    ])
    func followingMethod(_ unfinished: String) throws {
        let source = #"""
        class Example {
            string text = \#(unfinished)
            void Next() { var next = $"{other + 27}"; }
        }
        """#
        let result = try HighlightingCase(source, [:]).highlighted(.cSharp)
        let method = try #require(result.tokens.first { source[$0.range] == "Next" })
        let number = try #require(result.tokens.first { source[$0.range] == "27" })
        #expect(method.scopes == ["source.csharp", "function"])
        #expect(number.scopes == ["source.csharp", "interpolation", "number"])
    }

    @Test("Valid multiline code can contain declarations, type names and quoted semicolons", arguments: [
        "$\"{rows.Select(x => {\n    int n = 27;\n    return n + x;\n}).First()}\"",
        "$\"{obj is\n    int n && n == 27}\"",
        "$\"{42 +\n    int.Parse(\"27\") + 27}\"",
        "$\"{\";\" +\n    Read(27)}\"",
        "$\"{from item in rows\n    let count = item.Total + 27\n    select count}\""
    ])
    func multilineExpressions(_ source: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.cSharp)
        let number = try #require(result.tokens.first { source[$0.range] == "27" })
        #expect(number.scopes == ["source.csharp", "interpolation", "number"])
        #expect(result.tokens.last?.scopes == ["source.csharp", "string"])
    }

    @Test("Ordinary strings and escaped or undersized braces stay literal", arguments: [
        #""{Read(1)}""#, #"@"{Read(1)}""#, #""""{Read(1)}""""#, #"$"{{Read(1)}}""#, #"$@"{{Read(1)}}""#, #"$$"""{Read(1)}""""#
    ])
    func plainText(_ source: String) throws {
        try HighlightingCase(source, [source: .string]).check(.cSharp)
    }
}
