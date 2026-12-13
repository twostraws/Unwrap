//
//  TSXInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Template interpolation in TSX")
struct TSXInterpolationTests {
    @Test("Substitutions use the TSX grammar and return to the surrounding element", arguments: [
        HighlightingCase("<Panel<Row> title={`ID: ${format<User>(row.id, 42) as string}!`} active />", [
            "Panel": .tag, "Row": .className, "title": .attribute, "`ID: ": .string,
            "${": .operator, "format": .function, "User": .className, "row": .identifier,
            "id": .property, "42": .number, "as": .keyword, "string": .builtin,
            "}": .operator, "!`": .string, "active": .attribute
        ]),
        HighlightingCase("<Badge<`sku-${number}`> value={12} />", [
            "Badge": .tag, "`sku-": .string, "${": .operator, "number": .builtin,
            "}": .operator, "`": .string, "value": .attribute, "12": .number
        ]),
        HighlightingCase("<p>{`Row: ${format({ id: 7, title: '}' } /* } */ satisfies Row)}.`} Done</p>", [
            "`Row: ": .string, "format": .function, "id": .property, "7": .number, "'}'": .string,
            "/* } */": .comment, "satisfies": .keyword, "Row": .className, ".`": .string, "Done": .plain
        ]),
        HighlightingCase("<p>{`Line\r\n${/[}]/.test(text) // }\r\n ? 1 : 0} end`}<Icon /></p>", [
            "`Line\r\n": .string, "/[}]/": .regex, "test": .function, "// }": .comment,
            "1": .number, "0": .number, " end`": .string, "Icon": .tag
        ]),
        HighlightingCase("<Box label={`Start ${format<Row>(item.id, 25", [
            "`Start ": .string, "${": .operator, "format": .function, "Row": .className,
            "item": .identifier, "id": .property, "25": .number
        ])
    ])
    func typedExpressions(_ sample: HighlightingCase) throws {
        try sample.check(.tsx)
    }

    @Test("Only backtick strings in code interpolate, respecting escaped dollar signs")
    func literalText() throws {
        let source = #"<Badge label="`Hello ${name}`" value={'${x}'} text={`\${ignored} ${count}`} />"#
        let result = try HighlightingCase(source, [:]).highlighted(.tsx)
        let strings = result.tokens.filter { $0.kind == .string }.map { String(source[$0.range]) }
        #expect(strings == [#""`Hello ${name}`""#, "'${x}'", #"`\${ignored} "#, "`"])
        let expression = result.tokens.filter { $0.scopes.contains("interpolation") }
        #expect(expression.map { String(source[$0.range]) } == ["${", "count", "}"])
        #expect(expression.map(\.kind) == [.operator, .identifier, .operator])
    }

    @Test("Generic arrow parameters remain types and their JSX bodies remain elements", arguments: [
        "<T,>", "< T,>", "< /* note */ T,>", "<// note\r\nT,>", "< T extends {}>"
    ])
    func genericArrow(_ parameters: String) throws {
        let source = "`Render ${\(parameters)(row: T) => <Cell<T> value={row} />} here`; done()"
        let result = try HighlightingCase(source, [:]).highlighted(.tsx)
        let tags = result.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) }
        #expect(tags == ["Cell"])
        #expect(result.tokens.filter { source[$0.range] == "T" }.map(\.kind) == [.className, .className, .className])
        #expect(result.tokens.contains { source[$0.range] == "value" && $0.kind == .attribute })
        #expect(result.tokens.contains { source[$0.range] == " here`" && $0.kind == .string })
        #expect(result.tokens.last?.scopes == ["source.tsx", "function"])
    }

    @Test("Whitespace and comments around an element name preserve TSX child text")
    func spacedElement() throws {
        let source = "`Head ${render(< /* open */ X>It's {`Hi ${name}`}</ X >)} tail ${after}`; done()"
        try HighlightingCase(source, [
            "/* open */": .comment, "X": .tag, "It's": .plain, "`Hi ": .string,
            "name": .identifier, " tail ": .string, "after": .identifier, "done": .function
        ]).check(.tsx)
    }

    @Test("Nested templates in typed elements balance JSX braces and adjacent substitutions")
    func nestedElements() throws {
        let source = "`Start ${<Card<Row> title={`ID ${read(3)}!`}>Don't {hide}</Card>}${suffix} end`; done()"
        let result = try HighlightingCase(source, [:]).highlighted(.tsx)
        let tags = result.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) }
        #expect(tags == ["Card", "Card"])
        let boundaries = result.tokens.filter { ["${", "}"].contains(source[$0.range]) }
        #expect(boundaries.map { String(source[$0.range]) } == ["${", "${", "}", "}", "${", "}"])
        #expect(boundaries.allSatisfy { $0.kind == .operator })
        #expect(boundaries.map { token in token.scopes.count { $0 == "interpolation" } } == [1, 2, 2, 1, 1, 1])

        let expectedByDepth: [[String: SyntaxTokenKind]] = [
            ["`Start ": .string, " end`": .string, "done": .function],
            [
                "Card": .tag, "Row": .className, "title": .attribute, "`ID ": .string, "!`": .string,
                "Don't": .plain, "hide": .identifier, "suffix": .identifier
            ],
            ["read": .function, "3": .number]
        ]
        for (depth, expected) in expectedByDepth.enumerated() {
            for (text, kind) in expected {
                let token = try #require(result.tokens.first { source[$0.range] == text })
                #expect(token.kind == kind)
                #expect(token.scopes == ["source.tsx"] + Array(repeating: "interpolation", count: depth) + [kind.rawValue])
            }
        }
    }
}
