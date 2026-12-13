//
//  JavaScriptInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("JavaScript template substitutions")
struct JavaScriptInterpolationTests {
    @Test("A contextual name before division cannot turn two substitutions into one regex", arguments: [
        HighlightingCase("`head ${await / d} middle ${n / y} tail`", [
            "await": .identifier, "/": .operator, "d": .identifier, " middle ": .string, "n": .identifier, "y": .identifier
        ]),
        HighlightingCase("`${yield / divisor / factor}`", [
            "yield": .identifier, "divisor": .identifier, "/": .operator, "factor": .identifier
        ]),
        HighlightingCase("async function f() { return `${await /[}]/.test(text)}` }", [
            "await": .keyword, "/[}]/": .regex, "text": .identifier
        ]),
        HighlightingCase("function* gen() { return `${yield /[}]/ in patterns}` }", [
            "yield": .keyword, "/[}]/": .regex, "in": .keyword, "patterns": .identifier
        ])
    ])
    func contextualDivision(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }

    @Test("Nested and adjacent substitutions delimit code without coloring the surrounding text")
    func nestedScopes() throws {
        let source = #"`a ${render(`b ${n + 2} c`)}${ok} d`; next()"#
        let code = try HighlightingCase(source, [:]).highlighted(.javascript)
        #expect(code.tokens.map { String(source[$0.range]) } == [
            "`a ", "${", "render", "`b ", "${", "n", "+", "2", "}", " c`", "}", "${", "ok", "}", " d`", "next"
        ])
        #expect(code.tokens.map(\.kind) == [
            .string, .operator, .function, .string, .operator, .identifier, .operator, .number,
            .operator, .string, .operator, .operator, .identifier, .operator, .string, .function
        ])
        let depths = [0, 1, 1, 1, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 0, 0]
        for (token, depth) in zip(code.tokens, depths) {
            let scopes = ["source.javascript"] + Array(repeating: "interpolation", count: depth) + [token.kind.rawValue]
            #expect(token.scopes == scopes)
        }
    }

    @Test("Substitutions use JavaScript expression rules", arguments: [
        HighlightingCase("`Hi ${user?.name ?? fallback(10)}!`", [
            "`Hi ": .string, "${": .operator, "user": .identifier, "?.": .operator, "name": .property,
            "??": .operator, "fallback": .function, "10": .number, "}": .operator, "!`": .string
        ]),
        HighlightingCase(#"`x${({ value: "}" }).value}y`; done()"#, [
            "`x": .string, "value": .property, #""}""#: .string, "y`": .string, "done": .function
        ]),
        HighlightingCase(#"`x ${/[}`]/g.test(input) ? 'yes' : 'no'}!`"#, [
            "/[}`]/g": .regex, "test": .function, "input": .identifier, "'yes'": .string, "!`": .string
        ]),
        HighlightingCase(#"`${(() => { if (ready()) /[}]/.test(s); return count / 2 })()} end`"#, [
            "if": .keyword, "ready": .function, "/[}]/": .regex, "return": .keyword, "/": .operator,
            "2": .number, " end`": .string
        ]),
        HighlightingCase("`pré\r\n${nom // }\r\n + café(1) /* } */}\r\nfin`", [
            "`pré\r\n": .string, "nom": .identifier, "// }": .comment, "café": .function, "1": .number,
            "/* } */": .comment, "\r\nfin`": .string
        ]),
        HighlightingCase(#"String.raw`\${literal} ${actual(42)}\n`"#, [
            "raw": .function, #"`\${literal} "#: .string, "actual": .function, "42": .number, #"\n`"#: .string
        ]),
        HighlightingCase(#"`even \\${amount} and odd \\\${ignored}`"#, [
            #"`even \\"#: .string, "amount": .identifier, #" and odd \\\${ignored}`"#: .string
        ]),
        HighlightingCase("`first ${a}` + `second ${b}`; after()", [
            "`first ": .string, "a": .identifier, "`second ": .string, "b": .identifier, "after": .function
        ]),
        HighlightingCase("`half ${of / 2} tail`; done()", [
            "of": .identifier, "/": .operator, "2": .number, " tail`": .string, "done": .function
        ]),
        HighlightingCase("`${left}` / divisor / count", ["left": .identifier, "/": .operator, "count": .identifier])
    ])
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }

    @Test("Quoted JavaScript strings allow Unicode line and paragraph separators", arguments: [
        "\"foo\u{2028}bar}\"", "'foo\u{2029}bar}'", "\"foo\\\r\nbar}\""
    ])
    func unicodeSeparators(_ literal: String) throws {
        let source = "`begin ${\(literal) + suffix}finish`; const done = 97"
        let code = try HighlightingCase(source, [:]).highlighted(.javascript)
        let strings = code.tokens.filter { $0.kind == .string }
        #expect(strings.map { String(source[$0.range]) } == ["`begin ", literal, "finish`"])
        #expect(code.tokens.first { source[$0.range] == literal }?.scopes == ["source.javascript", "interpolation", "string"])
        #expect(code.tokens.first { source[$0.range] == "suffix" }?.kind == .identifier)
        #expect(code.tokens.last?.scopes == ["source.javascript", "number"])
    }

    @Test("Vertical tabs, form feeds and next-line characters stay inside comments, strings and regexes",
          arguments: ["\u{B}", "\u{C}", "\u{85}"])
    func embeddedWhitespace(_ space: String) throws {
        let comment = "// note\(space)} hidden"
        let pattern = "/x\(space)[}]/"
        let string = "'y\(space)}'"
        let source = "`a ${\(comment)\n\(pattern).test(\(string))} b`; done()"
        try HighlightingCase(source, [
            comment: .comment, pattern: .regex, string: .string, "test": .function, " b`": .string, "done": .function
        ]).check(.javascript)
    }

    @Test("All four ECMAScript line terminators end a line comment or unfinished regex", arguments: [
        "\r", "\n", "\r\n", "\u{2028}", "\u{2029}"
    ])
    func lineTerminators(_ newline: String) throws {
        let source = "`a ${// note\(newline)/partial\(newline)+ more} b`"
        try HighlightingCase(source, [
            "// note": .comment, "/partial": .regex, "more": .identifier, " b`": .string
        ]).check(.javascript)
    }

    @Test("A function or class expression ends an operand, while a declaration permits a regex", arguments: [
        HighlightingCase("`head ${function() {} / d} middle ${n / y} tail`", [
            "d": .identifier, " middle ": .string, "n": .identifier, "y": .identifier, " tail`": .string
        ]),
        HighlightingCase("`head ${function named(a) { return a } / d} tail`", [
            "named": .function, "/": .operator, "d": .identifier, " tail`": .string
        ]),
        HighlightingCase("`begin ${(() => { class A {} /[}]/.test(input) })()}finish`", [
            "class": .keyword, "A": .className, "/[}]/": .regex, "test": .function, "finish`": .string
        ]),
        HighlightingCase("`begin ${(() => { function f() {} /[}]/.test(s) })()}finish`", [
            "f": .function, "/[}]/": .regex, "test": .function, "finish`": .string
        ]),
        HighlightingCase("`begin ${class A {} / divisor}finish`", [
            "A": .className, "/": .operator, "divisor": .identifier, "finish`": .string
        ])
    ])
    func blockRoles(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }

    @Test("Escaped identifier code points preserve the complete source spelling and local role", arguments: [
        HighlightingCase(#"`begin ${\u0061 + more}finish`"#, [#"\u0061"#: .identifier, "more": .identifier, "finish`": .string]),
        HighlightingCase(#"`begin ${\u{62}eta + more}finish`"#, [#"\u{62}eta"#: .identifier, "more": .identifier, "finish`": .string]),
        HighlightingCase(#"`${m\u0061p\u{31}(2) + obj.\u{6e}ame}`"#, [
            #"m\u0061p\u{31}"#: .function, "2": .number, #"\u{6e}ame"#: .property
        ]),
        HighlightingCase(#"`${this.#\u0061 + \u{10428}x + a\u0301}`"#, [
            #"#\u0061"#: .property, #"\u{10428}x"#: .identifier, #"a\u0301"#: .identifier
        ]),
        HighlightingCase(#"`${\u0024\u005f + n\u200Dtwo}`"#, [#"\u0024\u005f"#: .identifier, #"n\u200Dtwo"#: .identifier])
    ])
    func escapedIdentifiers(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }

    @Test("Invalid escapes cannot absorb template delimiters or form an identifier", arguments: [
        #"\u0030first"#, #"\u{7d}"#, #"a\u{110000}"#, #"a\uD800"#, #"a\u00"#
    ])
    func invalidEscapes(_ spelling: String) throws {
        let source = "`${\(spelling)}tail`; next()"
        let code = try HighlightingCase(source, [:]).highlighted(.javascript)
        #expect(!code.tokens.contains { source[$0.range] == spelling })
        #expect(code.tokens.contains { source[$0.range] == "tail`" && $0.kind == .string })
        #expect(code.tokens.last?.scopes == ["source.javascript", "function"])
    }

    @Test("A dollar sign only starts a substitution in template text", arguments: [
        #""quoted ${if}""#, "'${item}'", #"`escaped \${value} and \``"#, "`$name and $5`", "`plain`"
    ])
    func plainText(_ literal: String) throws {
        let code = try HighlightingCase(literal, [:]).highlighted(.javascript)
        #expect(code.tokens.map(\.kind) == [.string])
        #expect(code.tokens.first?.range == literal.startIndex..<literal.endIndex)
        #expect(code.tokens.first?.scopes == ["source.javascript", "string"])
    }

    @Test("Incomplete substitutions preserve all code already typed", arguments: [
        HighlightingCase("`x ${", ["`x ": .string, "${": .operator]),
        HighlightingCase("`x ${load(user.id, 4", ["load": .function, "user": .identifier, "id": .property, "4": .number]),
        HighlightingCase("`x ${} y`", ["`x ": .string, "${": .operator, "}": .operator, " y`": .string]),
        HighlightingCase("`x ${price} more", ["price": .identifier, "}": .operator, " more": .string]),
        HighlightingCase("`x ${`inner ${compute(2)", ["`inner ": .string, "compute": .function, "2": .number])
    ])
    func partial(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }

    @Test("Deep nesting resumes ordinary highlighting without unbounded scopes")
    func deep() throws {
        let source = String(repeating: "`${", count: 256) + "value" + String(repeating: "}`", count: 256) + "; done()"
        let code = try HighlightingCase(source, [:]).highlighted(.javascript)
        #expect(code.tokens.filter { source[$0.range] == "${" && $0.kind == .operator }.count == 256)
        #expect(code.tokens.allSatisfy { $0.scopes.count <= 18 })
        #expect(code.tokens.last?.scopes == ["source.javascript", "function"])
    }
}
