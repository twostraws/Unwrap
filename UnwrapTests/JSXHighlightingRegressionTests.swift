//
//  JSXHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@MainActor
@Suite("JSX highlighting")
struct JSXHighlightingRegressionTests {
    @Test("JSX names retain their punctuation and take precedence over JavaScript vocabulary", arguments: [
        HighlightingCase(
            #"<my-switch data-state="on" aria-checked={true} />"#,
            ["my-switch": .tag, "data-state": .attribute, "aria-checked": .attribute, "true": .boolean]
        ),
        HighlightingCase(
            "<UI.Menu.Item key={row.id} selected />",
            ["UI.Menu.Item": .tag, "key": .attribute, "row": .identifier, "id": .property, "selected": .attribute]
        ),
        HighlightingCase(
            "<svg:use xlink:href='#shape' />",
            ["svg:use": .tag, "xlink:href": .attribute, "'#shape'": .string]
        ),
        HighlightingCase(
            "<$Dialog as='div' default class for Date />",
            ["$Dialog": .tag, "as": .attribute, "default": .attribute, "class": .attribute, "for": .attribute, "Date": .attribute]
        ),
        HighlightingCase(
            "<Écran données-café={été} />",
            ["Écran": .tag, "données-café": .attribute, "été": .identifier]
        )
    ])
    func names(_ sample: HighlightingCase) throws {
        try sample.check(.jsx)
    }

    @Test("Comments between tag delimiters and names keep their own tokens", arguments: [
        HighlightingCase(
            "< /* open */Panel>can't < / /* close */ Panel >; done()",
            ["/* open */": .comment, "Panel": .tag, "can't": .plain, "/* close */": .comment, "done": .function]
        ),
        HighlightingCase(
            "< // open\nPanel / /* close */ >; done()",
            ["// open": .comment, "Panel": .tag, "/* close */": .comment, "done": .function]
        ),
        HighlightingCase(
            "< /* open */ >child< / /* close */ >; done()",
            ["/* open */": .comment, "child": .plain, "/* close */": .comment, "done": .function]
        )
    ])
    func tagComments(_ sample: HighlightingCase) throws {
        try sample.check(.jsx)
    }

    @Test("Children are text until a nested element or an expression begins", arguments: [
        HighlightingCase(
            "<p>It's true // not a comment</p>; done()",
            ["It's true // not a comment": .plain, "done": .function]
        ),
        HighlightingCase(
            "<p>/* not JS */ &amp; 42 {total} items</p>",
            ["/* not JS */ &amp; 42": .plain, "total": .identifier, "items": .plain]
        ),
        HighlightingCase(
            "<><b>return false</b><br />After</>",
            ["<>": .tag, "</>": .tag, "return false": .plain, "br": .tag, "After": .plain]
        ),
        HighlightingCase(
            "<div>\r\n  Bonjour, {nom}!\r\n  <hr />\r\n</div>",
            ["Bonjour,": .plain, "nom": .identifier, "!": .plain, "hr": .tag]
        ),
        HighlightingCase(
            "<article>{/* <Fake /> */}Read https://example.com</article>; render()",
            ["/* <Fake /> */": .comment, "Read https://example.com": .plain, "render": .function]
        )
    ])
    func children(_ sample: HighlightingCase) throws {
        try sample.check(.jsx)
    }

    @Test("Attribute values use JSX quoting rules and nested JavaScript uses JavaScript rules", arguments: [
        HighlightingCase(
            "<a title=\"a\r\nb > {c}\" href='/'>link</a>",
            ["\"a\r\nb > {c}\"": .string, "href": .attribute, "'/'": .string]
        ),
        HighlightingCase(
            #"<Path value="C:\" enabled />"#,
            [#""C:\""#: .string, "enabled": .attribute]
        ),
        HighlightingCase(
            #"<Path value={"a\"}b"} ending />"#,
            [#""a\"}b""#: .string, "ending": .attribute]
        ),
        HighlightingCase(
            "<Row {...props} onClick={() => select(user.id)} active />",
            ["...": .operator, "props": .identifier, "=>": .operator, "select": .function, "id": .property, "active": .attribute]
        ),
        HighlightingCase(
            "<Box style={{ color: theme.primary }} data-id={item.id} />",
            ["color": .property, "theme": .identifier, "primary": .property, "data-id": .attribute, "item": .identifier]
        ),
        HighlightingCase(
            "<Pane visible={count > 0 && index<limit} disabled={false} />",
            ["count": .identifier, ">": .operator, "<": .operator, "limit": .identifier, "disabled": .attribute, "false": .boolean]
        ),
        HighlightingCase(
            "<List rows={items.map(item => <Row id={item.id} />)} busy />",
            ["items": .identifier, "map": .function, "Row": .tag, "id": .property, "busy": .attribute]
        ),
        HighlightingCase(
            "<Card icon=<Icon size={24} /> aria-hidden='true' />",
            ["Icon": .tag, "size": .attribute, "24": .number, "aria-hidden": .attribute, "'true'": .string]
        ),
        HighlightingCase(
            "<Card icon={<Icon size={24} />} text={`Hi ${name}`} compact />",
            [
                "Icon": .tag, "size": .attribute, "24": .number, "text": .attribute,
                "`Hi ": .string, "${": .operator, "name": .identifier, "}": .operator, "`": .string, "compact": .attribute
            ]
        ),
        HighlightingCase(
            "<Cell test={/[}]/.test(value) /* } */} tail />",
            ["/[}]/": .regex, "test": .function, "value": .identifier, "/* } */": .comment, "tail": .attribute]
        )
    ])
    func attributes(_ sample: HighlightingCase) throws {
        try sample.check(.jsx)
    }

    @Test("Elements can start in JavaScript expressions and finish back in JavaScript", arguments: [
        HighlightingCase(
            "export default () => <main>{ok ? <Success /> : <Error />}</main>",
            ["main": .tag, "ok": .identifier, "Success": .tag, "Error": .tag]
        ),
        HighlightingCase(
            "function render() { return /* comment */ <Panel>{ready && <Title />}</Panel> }",
            ["render": .function, "/* comment */": .comment, "Panel": .tag, "ready": .identifier, "Title": .tag]
        ),
        HighlightingCase(
            "root.render(/* view */ <div />); const n = price-tax;",
            ["div": .tag, "const": .keyword, "price": .identifier, "-": .operator, "tax": .identifier]
        ),
        HighlightingCase(
            "const children = [<A />, <B />]; const ratio = <X /> / count;",
            ["A": .tag, "B": .tag, "X": .tag, "/": .operator, "count": .identifier]
        )
    ])
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.jsx)
    }

    @Test("Ordinary JavaScript comparisons and literals never introduce tags or attributes", arguments: [
        "if (left<right && test()) return true;",
        "let x = values[i]<max || get()<limit;",
        "const result = count++<limit && 'x'<name;",
        "const small = a /* comment */ <b; const next = 1;",
        #"const sample = "<Fake />"; const match = /<Tag>/.test(sample);"#
    ])
    func javascript(_ source: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.jsx)
        #expect(result.tokens.allSatisfy { $0.kind != .tag && $0.kind != .attribute })
    }

    @Test("Opening and closing member names match through nested expressions")
    func pairedElements() throws {
        let source = "<UI.Card>{rows.map(row => <UI.Item>{row.name}</UI.Item>)}</UI.Card>"
        let result = try HighlightingCase(source, [:]).highlighted(.jsx)
        let tags = result.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) }
        #expect(tags == ["UI.Card", "UI.Item", "UI.Item", "UI.Card"])
    }

    @Test("Incomplete input still highlights its unambiguous prefix", arguments: [
        HighlightingCase("<Panel aria-lab", ["Panel": .tag, "aria-lab": .attribute]),
        HighlightingCase("<Panel title='unfinished", ["title": .attribute, "'unfinished": .string]),
        HighlightingCase("<p>Don't panic</", ["Don't panic": .plain]),
        HighlightingCase("<p>Start</ <b>Next</b></p>; done()", ["b": .tag, "Next": .plain, "done": .function]),
        HighlightingCase("<Row value={user.na", ["user": .identifier, "na": .property])
    ])
    func partialElements(_ sample: HighlightingCase) throws {
        try sample.check(.jsx)
    }
}
