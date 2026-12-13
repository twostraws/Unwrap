//
//  PythonInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Python replacement fields")
struct PythonInterpolationTests {
    @Test("Later format markers cannot move an unfinished field's recovery line", arguments: [
        "label = f'{n:>8\nprint(f'{total}')\nok = 1",
        "label = f\"{n:>8\r\nprint(f\"{total:4}\")\r\nok = 1",
        "label = f'{n\nprint(2) if ready else a[1:3]\nok = 1",
        "label = f'{n\nprint(2)  # later\nvalue: int = 3\nok = 1"
    ])
    func unfinishedFieldFollowedByMarkers(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.python)
        let output = try #require(code.tokens.first { source[$0.range] == "print" })
        #expect(output.kind == .builtin)
        #expect(!output.scopes.contains("interpolation"))
        #expect(try code.tokenKind(for: "ok") == .identifier)
        if source.contains("total") {
            let field = try #require(code.tokens.first { source[$0.range] == "total" })
            #expect(field.scopes == ["source.python", "interpolation", "identifier"])
        }
    }

    @Test("A completed multiline field resets recovery before the next unfinished field")
    func sequentialFields() throws {
        let source = "s = f'{n\n:>{width}} {m:3\nprint(42)"
        try HighlightingCase(source, ["width": .identifier, "m": .identifier, "print": .builtin]).check(.python)
    }

    @Test("Consecutive unfinished format specifications recover on each line")
    func repeatedUnfinishedFormats() throws {
        let source = String(repeating: "s = f\"{n:>8\nprint(f'{total}')\n", count: 32) + "ok = 1"
        let code = try HighlightingCase(source, [:]).highlighted(.python)
        let calls = code.tokens.filter { source[$0.range] == "print" }
        #expect(calls.count == 32)
        #expect(calls.allSatisfy { $0.scopes == ["source.python", "builtin"] })
        #expect(try code.tokenKind(for: "ok") == .identifier)
    }

    @Test("A format can have a multiline nested expression or a triple-quoted literal", arguments: [
        "s = f\"{n:>{\nwidth}} end\"",
        "s = f\"{n:>{width\n}} end\"",
        "s = f\"\"\"{n:\n>{width}} end\"\"\""
    ])
    func multilineFormats(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.python)
        let width = try #require(code.tokens.first { source[$0.range] == "width" })
        #expect(width.scopes == ["source.python", "interpolation", "interpolation", "identifier"])
        #expect(code.tokens.last?.kind == .string)
    }

    @Test("Fields accept Python's Unicode identifier characters")
    func unicodeIdentifiers() throws {
        try HighlightingCase(#"f"{℘} {x‿y} {a·b} {नमस्ते} {变量}""#, [
            "℘": .identifier, "x‿y": .identifier, "a·b": .identifier, "नमस्ते": .identifier, "变量": .identifier
        ]).check(.python)
        try HighlightingCase("@℘.x‿y\ndef a·b(): pass", ["@℘.x‿y": .attribute, "a·b": .function]).check(.python)
    }

    @Test("Unicode name escapes can supply a format fill character", arguments: [
        HighlightingCase(#"f"{name:\N{SPACE}>9} tail""#, [#"\N{SPACE}>9"#: .string, " tail\"": .string]),
        HighlightingCase(#"t"{item:\N{EN DASH}<{width}} end""#, [#"\N{EN DASH}<"#: .string, "width": .identifier, " end\"": .string]),
        HighlightingCase(#"rf"{name:\N{width}} tail""#, [#"\N"#: .string, "width": .identifier, " tail\"": .string]),
        HighlightingCase(#"t"{name:\\N{width}} tail""#, [#"\\N"#: .string, "width": .identifier, " tail\"": .string]),
        HighlightingCase(#"rf"{f'{x:\N{SPACE}^5}'} {rest}""#, [#"\N{SPACE}^5"#: .string, "rest": .identifier])
    ])
    func formatEscapes(_ example: HighlightingCase) throws {
        try example.check(.python)
    }

    @Test("Only Python source line endings terminate strings and field comments", arguments: [
        "\u{b}", "\u{c}", "\u{85}", "\u{2028}", "\u{2029}"
    ])
    func sourceLineEndings(_ separator: String) throws {
        let source = "f'left\(separator)right {n # ignore\(separator) }\r\n + x} end' # a\(separator) b\nprint(3)"
        try HighlightingCase(source, [
            "f'left\(separator)right ": .string, "# ignore\(separator) }": .comment, "x": .identifier,
            " end'": .string, "# a\(separator) b": .comment, "print": .builtin
        ]).check(.python)
    }

    @Test("A later assignment isn't a debug marker for an unfinished field", arguments: [
        "f'open {name", "t'open {name + ", "f'open {name!"
    ])
    func followingAssignment(_ fragment: String) throws {
        let code = try HighlightingCase("\(fragment)\nresume = 987", [:]).highlighted(.python)
        let outer = code.tokens.filter { !$0.scopes.contains("interpolation") }
        #expect(outer.map { String(code.source[$0.range]) } == [String(fragment.prefix(7)), "resume", "=", "987"])
    }

    @Test("Adjacent fields re-enter Python, then resume the enclosing string")
    func adjacentFields() throws {
        let example = HighlightingCase(#"f"Hi {user.name}{points(2) + len(items)}!" # done"#, [:])
        let code = try example.highlighted(.python)
        let tokens = code.tokens
        #expect(tokens.map { String(code.source[$0.range]) } == [
            "f\"Hi ", "{", "user", ".", "name", "}", "{", "points", "2", "+", "len", "items", "}", "!\"", "# done"
        ])
        #expect(tokens.map(\.kind) == [
            .string, .operator, .identifier, .operator, .property, .operator, .operator,
            .function, .number, .operator, .builtin, .identifier, .operator, .string, .comment
        ])
        for token in tokens {
            let inField = token.kind != .string && token.kind != .comment
            #expect(token.scopes.contains("interpolation") == inField)
        }
    }

    @Test("Debug expressions, conversions and literal format text", arguments: [
        HighlightingCase(#"f"{value=}, {count != 2!s}, {name!a}""#, ["value": .identifier, "=": .operator, "!=": .operator, "2": .number, "!s": .operator, "!a": .operator]),
        HighlightingCase(#"f"{len = !s} {int == type(n)} {size >= 4}""#, ["len": .builtin, "=": .operator, "!s": .operator, "int": .builtin, "==": .operator, ">=": .operator]),
        HighlightingCase(#"f"{n:=10} / {n:#08x}""#, ["n": .identifier, ":": .operator, "=10": .string, "#08x": .string, " / ": .string]),
        HighlightingCase(#"f"{(n := len(rows))!r}""#, [":=": .operator, "len": .builtin, "rows": .identifier, "!r": .operator]),
        HighlightingCase(#"t"{stamp:%Y-%m-%d} ({path!s})""#, ["stamp": .identifier, "%Y-%m-%d": .string, " (": .string, "path": .identifier, "!s": .operator]),
        HighlightingCase(#"f"{records[1:3] if active else []!r}""#, ["records": .identifier, "1": .number, ":": .operator, "3": .number, "if": .keyword, "else": .keyword, "!r": .operator]),
        HighlightingCase(#"f"{(lambda x: x * 2)(value)}""#, ["lambda": .keyword, "*": .operator, "2": .number, "value": .identifier])
    ])
    func formats(_ example: HighlightingCase) throws {
        try example.check(.python)
    }

    @Test("Nested fields in a format specifier have separate expressions")
    func formatFields() throws {
        let example = HighlightingCase(#"f"{price = !r:>{width() + 1}.{prec}f}""#, [:])
        let code = try example.highlighted(.python)
        #expect(code.tokens.map { String(code.source[$0.range]) } == [
            "f\"", "{", "price", "=", "!r", ":", ">", "{", "width", "+", "1", "}", ".", "{", "prec", "}", "f", "}", "\""
        ])
        #expect(code.tokens.map(\.kind) == [
            .string, .operator, .identifier, .operator, .operator, .operator, .string, .operator,
            .function, .operator, .number, .operator, .string, .operator, .identifier, .operator, .string, .operator, .string
        ])
        let nested = code.tokens.filter { $0.scopes.filter { $0 == "interpolation" }.count == 2 }
        #expect(nested.map { String(code.source[$0.range]) } == ["{", "width", "+", "1", "}", "{", "prec", "}"])
    }

    @Test("Nested strings and quoted braces don't end the expression")
    func nestedStrings() throws {
        let example = HighlightingCase(#"f"outer {f"inner {render('}', 42)} done"} end""#, [:])
        let code = try example.highlighted(.python)
        #expect(code.tokens.map { String(code.source[$0.range]) } == [
            "f\"outer ", "{", "f\"inner ", "{", "render", "'}'", "42", "}", " done\"", "}", " end\""
        ])
        let levels = code.tokens.map { $0.scopes.filter { $0 == "interpolation" }.count }
        #expect(levels == [0, 1, 1, 2, 2, 2, 2, 2, 1, 1, 0])
    }

    @Test("Literal braces and Unicode name escapes remain text", arguments: [
        HighlightingCase(#"f"{{not_code}} \N{GREEK SMALL LETTER PI} {π}""#, [#"f"{{not_code}} \N{GREEK SMALL LETTER PI} "#: .string, "π": .identifier]),
        HighlightingCase(#"rf"\N{value}""#, [#"rf"\N"#: .string, "value": .identifier]),
        HighlightingCase(#"F"{{literal()}}""#, [#"F"{{literal()}}""#: .string]),
        HighlightingCase("r'{x}' b'{y}' '{z}'", ["r'{x}'": .string, "b'{y}'": .string, "'{z}'": .string]),
        HighlightingCase("t'''{{{café}}}'''\r\nprint(1)", ["t'''{{": .string, "café": .identifier, "}}'''": .string, "print": .builtin])
    ])
    func escapes(_ example: HighlightingCase) throws {
        try example.check(.python)
    }

    @Test("Multiline comments and incomplete fields preserve their code", arguments: [
        HighlightingCase("f\"{render(\r\n# comment } and '\r\n'key', 2)}\" + after", ["render": .function, "# comment } and '": .comment, "'key'": .string, "2": .number, "after": .identifier]),
        HighlightingCase("f'open {total + 2", ["f'open ": .string, "{": .operator, "total": .identifier, "+": .operator, "2": .number]),
        HighlightingCase("f'{n:.{precision", ["n": .identifier, ":": .operator, ".": .string, "precision": .identifier]),
        HighlightingCase("t'{} {", ["t'": .string, "{": .operator, "}": .operator, " ": .string])
    ])
    func recovery(_ example: HighlightingCase) throws {
        try example.check(.python)
    }

    @Test("An unfinished field leaves the next statement outside the string")
    func unfinishedField() throws {
        let example = HighlightingCase("f\"open {name\r\nprint(t\"{message}\")", [:])
        let code = try example.highlighted(.python)
        let body = code.tokens.filter { $0.scopes.contains("interpolation") }
        #expect(body.map { String(code.source[$0.range]) } == ["{", "name", "{", "message", "}"])
        #expect(body.allSatisfy { $0.scopes.count == 3 })
        let output = try #require(code.tokens.first { code.source[$0.range] == "print" })
        #expect(output.scopes == ["source.python", "builtin"])
    }
}
