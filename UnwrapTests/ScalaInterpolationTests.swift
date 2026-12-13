//
//  ScalaInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Scala string interpolation")
struct ScalaInterpolationTests {
    @Test("Adjacent substitutions each have their own exact range and scope")
    func adjacent() throws {
        let source = #"s"Hi $first$last${score(2) + 1}!".trim"#
        let result = try HighlightingCase(source, [:]).highlighted(.scala)
        #expect(result.tokens.map { String(source[$0.range]) } == [
            "s\"Hi ", "$", "first", "$", "last", "${", "score", "2", "+", "1", "}", "!\"", ".", "trim"
        ])
        #expect(result.tokens.map(\.kind) == [
            .string, .operator, .identifier, .operator, .identifier, .operator, .function, .number,
            .operator, .number, .operator, .string, .operator, .property
        ])
        for (index, token) in result.tokens.enumerated() {
            let scopes = (1...10).contains(index) ? ["source.scala", "interpolation"] : ["source.scala"]
            #expect(token.scopes == scopes + [token.kind.rawValue])
        }
    }

    @Test("Interpolators preserve literal text, formatting and escapes", arguments: [
        HighlightingCase(#"f"$price%1.2f / ${tax(3)}%04d""#, [
            "f\"": .string, "price": .identifier, "%1.2f / ": .string, "tax": .function, "3": .number, "%04d\"": .string
        ]),
        HighlightingCase(#"raw"C:\$folder\$file.txt""#, [
            "raw\"C:\\": .string, "folder": .identifier, "\\": .string, "file": .identifier, ".txt\"": .string
        ]),
        HighlightingCase(#"sql"WHERE id = ${user.id} AND age > $âge_2""#, [
            "sql\"WHERE id = ": .string, "user": .identifier, "id": .property, " AND age > ": .string, "âge_2": .identifier
        ]),
        HighlightingCase(#"s"$this.name $"$$${cash}$" $${literal}""#, [
            "this": .keyword, ".name $\"$$": .string, "cash": .identifier, "$\" $${literal}\"": .string
        ]),
        HighlightingCase("s\"\"\"first $who\r\n${if (ok) \"\"\"yes\"\"\" else \"no\"}\r\nend\"\"\"", [
            "s\"\"\"first ": .string, "who": .identifier, "\r\n": .string, "if": .keyword,
            "\"\"\"yes\"\"\"": .string, "else": .keyword, "\"no\"": .string, "\r\nend\"\"\"": .string
        ])
    ])
    func styles(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }

    @Test("Custom interpolator names can end in operators", arguments: [
        "pipe_+", "i_++", "ratio_/", "op_⊕", "tag_?", "fetch_!", "μ_+", "tag_:", "tag_=", "select__!!"
    ])
    func mixedNames(_ prefix: String) throws {
        try HighlightingCase("\(prefix)\"Hi $friend\" + \(prefix)\"\"\"test $who ${43}\"\"\"", [
            "\(prefix)\"Hi ": .string, "friend": .identifier, "\(prefix)\"\"\"test ": .string,
            "who": .identifier, "${": .operator, "43": .number, "}": .operator
        ]).check(.scala)
    }

    @Test("The nested scanner recognizes the same mixed prefix before an escaped quote")
    func nestedMixedName() throws {
        let source = #"s"head ${tag_+"say $"$inner$" ${show("}")}"} tail $outer".trim"#
        let result = try HighlightingCase(source, [:]).highlighted(.scala)
        for (text, depth) in ["tag_+\"say $\"": 1, "inner": 2, "show": 2, " tail ": 0, "outer": 1, "trim": 0] {
            let token = try #require(result.tokens.first { source[$0.range] == text })
            #expect(token.scopes.count { $0 == "interpolation" } == depth)
        }
    }

    @Test("Operators stay outside shorthand substitutions and separated prefixes", arguments: [
        HighlightingCase(#"s"$foo_+ more $who""#, ["foo_": .identifier, "+ more ": .string, "who": .identifier]),
        HighlightingCase(#"pipe_+ "$literal""#, ["pipe_+": .identifier, "\"$literal\"": .string]),
        HighlightingCase(#"foo_/* gap */"$literal""#, ["foo_": .identifier, "/* gap */": .comment, "\"$literal\"": .string]),
        HighlightingCase(#"a+"$literal""#, ["a": .identifier, "+": .operator, "\"$literal\"": .string])
    ])
    func mixedBoundaries(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }

    @Test("Plain strings and doubled dollars have no code scopes", arguments: [
        #""$name ${price(42)}""#,
        #""""${literal} $object""""#,
        #"s"$${literal} $$name $"quoted$"""#,
        #"raw"\\$$folder\\$${file}""#
    ])
    func literal(_ source: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.scala)
        #expect(result.tokens == [
            SyntaxToken(kind: .string, range: source.startIndex..<source.endIndex, scopes: ["source.scala", "string"])
        ])
    }

    @Test("Nested strings re-enter Scala and unwind at the right brace")
    func nested() throws {
        let source = #"s"${items.map { x => s"<$x: ${render("}", 42)}>" }.mkString(", ")} tail"; val done = true"#
        let result = try HighlightingCase(source, [:]).highlighted(.scala)
        let markers = result.tokens.filter { $0.kind == .operator && source[$0.range] == "}" }
        #expect(markers.map { $0.scopes.count { $0 == "interpolation" } } == [2, 1])
        for (text, depth) in ["map": 1, "s\"<": 1, "render": 2, "\"}\"": 2, "42": 2, "mkString": 1, " tail\"": 0, "done": 0] {
            let token = try #require(result.tokens.first { source[$0.range] == text })
            #expect(token.scopes.count { $0 == "interpolation" } == depth)
        }
    }

    @Test("Comments, nested blocks and quoted names can contain closing braces", arguments: [
        HighlightingCase(#"s"${f(/* } /* } */ */ '}', `a}b`)}!""#, [
            "f": .function, "/* } /* } */ */": .comment, "'}'": .string, "`a}b`": .identifier, "!\"": .string
        ]),
        HighlightingCase("s\"${val x = 2 // }\r\nx + read(3)} tail\"", [
            "val": .keyword, "2": .number, "// }": .comment, "+": .operator, "read": .function, "3": .number, " tail\"": .string
        ]),
        HighlightingCase(#"s"${x match { case"$" => 1; case _ => 2 }} tail".trim"#, [
            "case": .keyword, "\"$\"": .string, "2": .number, "}": .operator, " tail\"": .string, "trim": .property
        ]),
        HighlightingCase(#"s"${xs.map { case x: Int => x * 2 }}${ys.size}""#, [
            "map": .function, "case": .keyword, "Int": .builtin, "=>": .operator, "*": .operator, "2": .number, "size": .property
        ])
    ])
    func code(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }

    @Test("Partial substitutions stop at the editor boundary", arguments: [
        HighlightingCase("s\"${", ["s\"": .string, "${": .operator]),
        HighlightingCase("s\"$first ${sum(12", ["first": .identifier, "sum": .function, "12": .number]),
        HighlightingCase("s\"${value.id\r\nval done = true", [
            "value": .identifier, "id": .property, "val": .keyword, "done": .identifier, "true": .boolean
        ]),
        HighlightingCase("s\"${}$name\"", ["${": .operator, "}": .operator, "name": .identifier, "\"": .string])
    ])
    func partial(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }
}
