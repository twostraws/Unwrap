//
//  DartInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Dart string interpolation")
struct DartInterpolationTests {
    @Test("Adjacent shorthand and braced expressions leave exact string segments")
    func adjacentExpressions() throws {
        let source = "'Hi $first$_last2: ${format(42)}${user.name}!'; return true;"
        let code = try HighlightingCase(source, [:]).highlighted(.dart)
        let expected: [(String, SyntaxTokenKind)] = [
            ("'Hi ", .string), ("$", .operator), ("first", .identifier),
            ("$", .operator), ("_last2", .identifier), (": ", .string),
            ("${", .operator), ("format", .function), ("42", .number), ("}", .operator),
            ("${", .operator), ("user", .identifier), (".", .operator), ("name", .property),
            ("}", .operator), ("!'", .string), ("return", .keyword), ("true", .boolean)
        ]
        #expect(code.tokens.count == expected.count)
        for (token, (text, kind)) in zip(code.tokens, expected) {
            #expect(source[token.range] == text)
            #expect(token.kind == kind)
            let outside = ["'Hi ", ": ", "!'", "return", "true"].contains(text)
            let scopes = outside ? ["source.dart"] : ["source.dart", "interpolation"]
            #expect(token.scopes == scopes + [kind.rawValue])
        }
    }

    @Test("Comments, maps and recursive strings keep their own interpolation depth")
    func nestedExpressions() throws {
        let source = "'''東京\r\n${format({'key': 'inner $name ${measure(3)}'}, /* } /* ' */ */ r'$raw')}\r\nend'''; final done = 1;"
        let code = try HighlightingCase(source, [:]).highlighted(.dart)
        let expected: [[String: SyntaxTokenKind]] = [
            ["'''東京\r\n": .string, "\r\nend'''": .string, "done": .identifier, "1": .number],
            ["format": .function, "'key'": .string, "'inner ": .string, "/* } /* ' */ */": .comment, "r'$raw'": .string],
            ["$": .operator, "name": .identifier, "measure": .function, "3": .number]
        ]
        for (depth, expectations) in expected.enumerated() {
            for (text, kind) in expectations {
                let token = try #require(code.tokens.first { source[$0.range] == text })
                #expect(token.kind == kind)
                #expect(token.scopes.count { $0 == "interpolation" } == depth)
            }
        }
        let closes = code.tokens.filter { source[$0.range] == "}" }
        #expect(closes.map { $0.scopes.count { $0 == "interpolation" } } == [2, 1])
    }

    @Test("Only valid, unescaped interpolation markers split the literal", arguments: [
        HighlightingCase("'$this.user $nameさん'", [
            "this": .keyword, ".user ": .string, "name": .identifier, "さん'": .string
        ]),
        HighlightingCase(#""\$name \\$_id \${skip()} ${run()}""#, [
            #""\$name \\"#: .string, "_id": .identifier, #" \${skip()} "#: .string, "run": .function
        ]),
        HighlightingCase("'$1 $ $ok $'", ["'$1 $ ": .string, "ok": .identifier, " $'": .string]),
        HighlightingCase("'a${pair.$1 ?? value}b'", ["'a": .string, "$1": .property, "??": .operator, "b'": .string]),
        HighlightingCase("'${read( // } ' ignored\r\n'key')} after'", [
            "read": .function, "// } ' ignored": .comment, "'key'": .string, " after'": .string
        ]),
        HighlightingCase("'${value is int ? value + 1 : 0}'", [
            "is": .keyword, "int": .builtin, "?": .operator, "+": .operator, "1": .number
        ]),
        HighlightingCase("'${} $next'", ["${": .operator, "}": .operator, "next": .identifier]),
        HighlightingCase("'partial ${", ["'partial ": .string, "${": .operator]),
        HighlightingCase("'partial ${load('x', 12", ["load": .function, "'x'": .string, "12": .number]),
        HighlightingCase("'incomplete $name\r\nfinal ready = true;", [
            "name": .identifier, "final": .keyword, "ready": .identifier, "true": .boolean
        ])
    ])
    func boundaries(_ sample: HighlightingCase) throws {
        try sample.check(.dart)
    }

    @Test("Raw and escaped examples contain no interpolation scopes", arguments: [
        #"r'$name ${count + 1}'"#,
        #"r"""${hello("world")} $this""""#,
        #"'\$name \${call(2)}'"#,
        "r'''\r\n${run()} $name\r\n'''"
    ])
    func rawStrings(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.dart)
        #expect(code.tokens.count == 1)
        let token = try #require(code.tokens.first)
        #expect(source[token.range] == source)
        #expect(token.scopes == ["source.dart", "string"])
    }
}
