//
//  TSXHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("TypeScript and JSX in the same expression")
struct TSXHighlightingRegressionTests {
    @Test("A signature in element text cannot turn a closing tag into a regex", arguments: [
        "const sig = <code>(a: number): string</code>;",
        "const sig = <code>(a: number): string;</code>;",
        "const sig = <code>(input: T): string | null; more text</code>;",
        "const sig = <code>(): void</code>;",
        "const sig = <code>(value: T) => T</code>;",
        "const sig = <code>(a: number): string\n</code >;",
        "const sig = <code>(a: number): <b>string</b></code>;"
    ])
    func signatureAsText(_ fragment: String) throws {
        let source = fragment + " const next = 42;"
        let code = try HighlightingCase(source, [:]).highlighted(.tsx)
        #expect(code.tokens.filter { source[$0.range] == "code" }.map(\.kind) == [.tag, .tag])
        #expect(!code.tokens.contains { $0.kind == .regex })
        #expect(try code.tokenKind(for: "42") == .number)
    }

    @Test("A later JSX element cannot steal a generic type signature")
    func genericTypeAndElement() throws {
        let source = "type View = <T>(x: T) => ReactNode; const el = <T>text</T>;"
        let code = try HighlightingCase(source, [:]).highlighted(.tsx)
        #expect(code.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) } == ["T", "T"])
        #expect(try code.tokenKind(for: "=>") == .operator)
    }

    @Test("Only element names are tags", arguments: [
        ("const render = <T,>(x: T) => <Value item={x} />", ["Value"]),
        ("const view = <T extends Row>(x: T) => <Row />", ["Row"]),
        ("const draw = <T extends Row> /* note */ (x: T) => <Row />", ["Row"]),
        ("const draw = <T extends /* note */ Row>(x: T) => <Row />", ["Row"]),
        ("const render = <T extends Record<string, unknown>>(x: T) => <Cell />", ["Cell"]),
        ("const pair = <A, B>(a: A, b: B) => <Pair<A, B> />", ["Pair"]),
        ("const render = <const T extends string[]>(x: T) => <List />", ["List"]),
        ("const draw = <T /* item */,>(x: T) => <Node />", ["Node"]),
        ("const draw = <T = Item>(x: T) => <Node />", ["Node"]),
        ("type View = <T>(x: T) => ReactNode; const el = <Card />", ["Card"]),
        ("interface View { <T>(x: T): ReactNode }", []),
        ("function List<T>(p: Props<T>) { return <Grid<T> rows={p.items} /> }", ["Grid"]),
        ("const rows = useState<Array<Row>>([]); rows.map(x => <Row />)", ["Row"]),
        ("const view = x<limit && y>0 ? <Small /> : <Large />", ["Small", "Large"]),
        ("const view = <Box>{x<limit ? <Icon /> : null}</Box>", ["Box", "Icon", "Box"]),
        ("const view = <Form render={<T,>(x: T) => <Field<T> />} />", ["Form", "Field"]),
        ("const view = <Form<User> icon=<Icon /> />", ["Form", "Icon"]),
        ("const child = <Message>(optional)</Message>", ["Message", "Message"]),
        ("const view = <Card extends={theme} />", ["Card"]),
        ("const view = <Card extends id='test' />", ["Card"]),
        ("const partial = <T,", []),
        ("const partial = <T extends Item", []),
        ("const partial = <T extends Item>(item: T)", []),
        ("const partial = <Box<Readonly<Row", ["Box"])
    ])
    func elementNames(source: String, names: [String]) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.tsx)
        let tags = code.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) }
        #expect(tags == names)
    }

    @Test("Type arguments end before component properties and children", arguments: [
        HighlightingCase("<Select<number> value={42} />", [
            "Select": .tag, "number": .builtin, "value": .attribute, "42": .number
        ]),
        HighlightingCase("<UI.Table<Map<Key, Row>> data-id=\"rows\" rows={items} />", [
            "UI.Table": .tag, "Map": .builtin, "Key": .className, "Row": .className,
            "data-id": .attribute, "rows": .attribute, "items": .identifier
        ]),
        HighlightingCase("<Box<Array<Item>>>Don't // parse this</Box>", [
            "Array": .builtin, "Item": .className, "Don't // parse this": .plain
        ]),
        HighlightingCase("<List<(x: Row) => string> convert={format} />", [
            "Row": .className, "=>": .operator, "string": .builtin, "convert": .attribute, "format": .identifier
        ]),
        HighlightingCase("<Field<\"a>b\" | null> optional />", [
            "\"a>b\"": .string, "null": .keyword, "optional": .attribute
        ]),
        HighlightingCase(#"<Field<'a\'>b'> selected />"#, [
            #"'a\'>b'"#: .string, "selected": .attribute
        ]),
        HighlightingCase("<Grid<{ id: number } /* > */> rows={users} />", [
            "number": .builtin, "/* > */": .comment, "rows": .attribute, "users": .identifier
        ]),
        HighlightingCase("<Étiquette<Élément>\r\n  aria-label=\"été\" nom={café} />", [
            "Étiquette": .tag, "Élément": .className, "aria-label": .attribute,
            "\"été\"": .string, "nom": .attribute, "café": .identifier
        ]),
        HighlightingCase("<Box<User />; const next = <Panel />", [
            "User": .className, "next": .identifier, "Panel": .tag
        ]),
        HighlightingCase("const note = <strong>(required): yes</strong>", [
            "strong": .tag, "(required): yes": .plain
        ])
    ])
    func typedElements(_ sample: HighlightingCase) throws {
        try sample.check(.tsx)
    }

    @Test("Braced code keeps TypeScript context and returns to JSX", arguments: [
        HighlightingCase("<Box active={data.length > 0} title={data[0]?.name} />", [
            "data": .identifier, "length": .property, "title": .attribute, "name": .property
        ]),
        HighlightingCase("<Box<Array<Item>> value={bits >> 2} enabled />", [
            "value": .attribute, "bits": .identifier, ">>": .operator, "enabled": .attribute
        ]),
        HighlightingCase("<List render={(item: Item) => <Cell key={item.id} />} disabled />", [
            "Item": .className, "Cell": .tag, "key": .attribute, "id": .property, "disabled": .attribute
        ]),
        HighlightingCase("<Form {...(props satisfies Props<User>)} type=\"button\" />", [
            "...": .operator, "props": .identifier, "satisfies": .keyword, "User": .className, "type": .attribute
        ]),
        HighlightingCase(#"<Input valid={/^[<>}]+$/.test(text)} label={`hello ${name}`} />"#, [
            "/^[<>}]+$/": .regex, "test": .function, "label": .attribute,
            "`hello ": .string, "${": .operator, "name": .identifier, "}": .operator, "`": .string
        ]),
        HighlightingCase("<>{/* <Button /> */}<p>{convert<User>(value)}</p></>", [
            "<>": .tag, "/* <Button /> */": .comment, "convert": .function, "User": .className, "</>": .tag
        ])
    ])
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.tsx)
    }

    @Test("The same spelling can be an element, type argument, property, and value")
    func repeatedNames() throws {
        let source = "<T<T> name={name}>{name}</T>"
        let code = try HighlightingCase(source, [:]).highlighted(.tsx)
        #expect(code.tokens.filter { source[$0.range] == "T" }.map(\.kind) == [.tag, .className, .tag])
        #expect(code.tokens.filter { source[$0.range] == "name" }.map(\.kind) == [.attribute, .identifier, .identifier])
    }
}
