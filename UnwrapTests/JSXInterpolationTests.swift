//
//  JSXInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@MainActor
@Suite("JSX template interpolation")
struct JSXInterpolationTests {
    @Test("Nested and adjacent substitutions return to the enclosing attribute")
    func attributeScopes() throws {
        let source = "<View title={`A ${label(`N ${pad(2)}!`)}${suffix}`} active />; done()"
        let result = try HighlightingCase(source, [:]).highlighted(.jsx)
        #expect(result.tokens.map { String(source[$0.range]) } == [
            "View", "title", "=", "`A ", "${", "label", "`N ", "${", "pad", "2", "}",
            "!`", "}", "${", "suffix", "}", "`", "active", "/>", "done"
        ])
        #expect(result.tokens.map(\.kind) == [
            .tag, .attribute, .operator, .string, .operator, .function, .string, .operator, .function, .number, .operator,
            .string, .operator, .operator, .identifier, .operator, .string, .attribute, .plain, .function
        ])
        let depths = [0, 0, 0, 0, 1, 1, 1, 2, 2, 2, 2, 1, 1, 1, 1, 1, 0, 0, 0, 0]
        for (token, depth) in zip(result.tokens, depths) {
            let scopes = ["source.jsx"] + Array(repeating: "interpolation", count: depth) + [token.kind.rawValue]
            #expect(token.scopes == scopes)
        }
    }

    @Test("Child templates preserve JavaScript and JSX boundaries", arguments: [
        HighlightingCase(
            "<View>{`Item ${render(<b>It's ready</b>)} end`}</View>; done()",
            ["`Item ": .string, "render": .function, "b": .tag, "It's ready": .plain, " end`": .string, "done": .function]
        ),
        HighlightingCase(
            #"<p>{`A ${<Icon title="}" size={scale(3)} />} B`} next</p>"#,
            ["Icon": .tag, "title": .attribute, #""}""#: .string, "size": .attribute, "scale": .function, "3": .number, " B`": .string, "next": .plain]
        ),
        HighlightingCase(
            "<p>{`Outer ${render(<><Icon title={`Inner ${sum(8)}`} /> // text</>)} end`} next</p>",
            [
                "<>": .tag, "Icon": .tag, "title": .attribute, "`Inner ": .string, "sum": .function, "8": .number,
                "// text": .plain, "</>": .tag, " end`": .string, "next": .plain
            ]
        ),
        HighlightingCase(
            """
            <p>{`Line
            ${check({ value: '}' }, /[}]/, /* } */ item.id // }
            )}!`} after</p>
            """,
            [
                "`Line\n": .string, "check": .function, "value": .property, "'}'": .string, "/[}]/": .regex,
                "/* } */": .comment, "id": .property, "// }": .comment, "}": .operator, "!`": .string, "after": .plain
            ]
        ),
        HighlightingCase(
            #"<p>{`\${ignored()} \\${show(8)}!`}</p>"#,
            [#"`\${ignored()} \\"#: .string, "show": .function, "8": .number, "!`": .string]
        ),
        HighlightingCase(
            "<p>{`Part ${format(row.name, 4",
            ["`Part ": .string, "${": .operator, "format": .function, "row": .identifier, "name": .property, "4": .number]
        )
    ])
    func children(_ sample: HighlightingCase) throws {
        try sample.check(.jsx)
    }

    @Test("Whitespace in JSX delimiters preserves the enclosing substitution", arguments: [
        "< Panel>can't {child}</Panel>", "<\tPanel>can't {child}</Panel>", "<\nPanel>can't {child}</Panel>",
        "</* note */Panel>can't {child}</Panel>", "< // note\nPanel>can't {child}</Panel>",
        "<Panel>{child}</ Panel>", "<Panel>{child}< /Panel>", "<Panel value={child}/ >",
        "< >{child}</>", "<>{child}</ >"
    ])
    func spacedElements(_ element: String) throws {
        let source = "<div>{`Hello ${render(\(element)) + later} tail ${finish}`}</div>; done()"
        let result = try HighlightingCase(source, [:]).highlighted(.jsx)
        let identifiers = result.tokens.filter { $0.kind == .identifier }
        #expect(identifiers.map { String(source[$0.range]) } == ["child", "later", "finish"])
        #expect(identifiers.allSatisfy { $0.scopes == ["source.jsx", "interpolation", "identifier"] })
        #expect(result.tokens.contains { $0.kind == .string && source[$0.range] == " tail " })
        #expect(result.tokens.last?.scopes == ["source.jsx", "function"])
    }

    @Test("Spaced JSX delimiters leave the next template in JavaScript", arguments: [
        "< Panel>can't { `${guest}` }</Panel>", "<Panel title={`${guest}`}/ >",
        "<Panel>{`${guest}`}</ Panel>", "<Panel>{`${guest}`}< /Panel>", "< >can't {`${guest}`}</>"
    ])
    func followingTemplate(_ element: String) throws {
        let source = "\(element); const message = `Hi ${friend}`; resume(879)"
        let result = try HighlightingCase(source, [:]).highlighted(.jsx)
        let names = result.tokens.filter { $0.kind == .identifier && $0.scopes.contains("interpolation") }
        #expect(names.map { String(source[$0.range]) } == ["guest", "friend"])
        #expect(result.tokens.last?.scopes == ["source.jsx", "number"])
    }

    @Test("Quoted attributes, ordinary JavaScript strings and escaped markers stay literal")
    func literalText() throws {
        let source = #"<Text title="${skip()}" text={'${other}'}>{`\${ignored()}`}</Text>"#
        let result = try HighlightingCase(source, [:]).highlighted(.jsx)
        let strings = result.tokens.filter { $0.kind == .string }
        #expect(strings.map { String(source[$0.range]) } == [#""${skip()}""#, "'${other}'", #"`\${ignored()}`"#])
        #expect(result.tokens.allSatisfy { !$0.scopes.contains("interpolation") })
    }
}
