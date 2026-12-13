//
//  TypeScriptHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("TypeScript highlighting in context")
struct TypeScriptHighlightingRegressionTests {
    @Test("Object and type members resume after nested values", arguments: [
        SyntaxLanguage.typescript, .tsx
    ], [
        "const obj = { a: f(), b: 1, c: [1] };",
        "const obj = { a: [f(1), g(2)], b: { d: h() }, c: 1 };",
        "const obj = { a: items[0], b: f(g()), c: 2 };",
        "const obj = { a: () => (1), b: true, c: false };",
        "const obj = { a: '(', b: /[(]/, /* [ */ c: 1 };",
        "const obj = { a: `${f()}`, b: 2, c: 3 };",
        "const obj = { a: f(), /* [ */ b: 1, c: 2 };",
        "const obj = { a: f(), b /* key */: 1, c: 2 };",
        "const obj = { a: f(), b: () => { return g() }, c: 2 };",
        "interface Obj { a(x: T, y: U): R, b?: number, c: string }",
        "type Obj = { a: (x: number) => void, b: string[], c: boolean }",
        "function f(): { a: number, b: string, c: number } { throw Error() }",
        "type Factory = () => { a: number, b: string, c: number };",
        "const obj = { a: 1 as const, b: f(), c: [1] };",
        "const obj = { const: f(), b: 1, c: 2 };",
        "const obj = { a: f(), " + String(repeating: " ", count: 300) + "b: 1, c: 2 };"
    ])
    func nestedMemberValues(_ language: SyntaxLanguage, _ source: String) throws {
        try HighlightingCase(source, ["b": .property, "c": .property]).check(language)
    }

    @Test("Function parameters, tuple labels and locals remain identifiers inside braces", arguments: [
        SyntaxLanguage.typescript, .tsx
    ], [
        "interface API { f(a: T, b: U): void }",
        "interface API { f(a: { x: T }, b: U): void }",
        "type Obj = { pair: [a: number, b: string] }",
        "const obj = { f: (a: string, b: number) => a };",
        "function f() { const a = g(), b: number = 1; }",
        "function f(): void { const a = g(), b: number = 1; }",
        "const f = () => { let a = g(), b: number = 1; }",
        "class C { m(): void { const a = g(), b: number = 1; } }"
    ])
    func nestedBindings(_ language: SyntaxLanguage, _ source: String) throws {
        try HighlightingCase(source, ["b": .identifier]).check(language)
    }

    @Test("Switch clauses and for-of separators do not introduce methods", arguments: [
        SyntaxLanguage.typescript, .tsx
    ], [
        HighlightingCase("switch (x) { case (Code.A): break; default: return false; }", ["case": .keyword, "default": .keyword]),
        HighlightingCase("interface API { case(n: number): string; default: number }", ["case": .function, "default": .property]),
        HighlightingCase("for (const item of (list ?? [])) process(item)", ["of": .keyword]),
        HighlightingCase("for (const [k, v] of (pairs)) use(k, v)", ["of": .keyword]),
        HighlightingCase("for (const item of (await load())) process(item)", ["of": .keyword]),
        HighlightingCase("for (const item of <T>(list)) process(item)", ["of": .keyword]),
        HighlightingCase("const n = of(value);", ["of": .function]),
        HighlightingCase("items.of<number>(1)", ["of": .function])
    ])
    func controlFlowWords(_ language: SyntaxLanguage, _ sample: HighlightingCase) throws {
        try sample.check(language)
    }

    @Test("Type argument lookahead respects statement and group boundaries", arguments: [
        SyntaxLanguage.typescript, .tsx
    ], [
        HighlightingCase("for (let i = 0; i < limit; i++) { if (score > (best ?? 0)) run() }", ["limit": .identifier, "run": .function]),
        HighlightingCase("if (a < b) { return c > (d) }", ["a": .identifier]),
        HighlightingCase("const test = x < y; const other = z > (w);", ["x": .identifier]),
        HighlightingCase("const test = [x < y]; z > (w);", ["x": .identifier]),
        HighlightingCase("const test = { ok: x < y }; z > (w);", ["x": .identifier]),
        HighlightingCase("map<{ id: number; fn: (x: T) => Array<U> }>(list)", ["map": .function]),
        HighlightingCase("load<Map<K, [T, U]>>(key)", ["load": .function])
    ])
    func boundedGenericCalls(_ language: SyntaxLanguage, _ sample: HighlightingCase) throws {
        try sample.check(language)
        let code = try sample.highlighted(language)
        #expect(!code.tokens.contains { code.source[$0.range] == "i" && $0.kind == .function })
    }

    @Test("Type operators, declarations and standard library types", arguments: [
        HighlightingCase("declare namespace tools { export interface result<T> {} }", [
            "declare": .keyword, "namespace": .keyword, "tools": .className, "result": .className
        ]),
        HighlightingCase("declare global { interface Window {} }", ["global": .keyword, "Window": .className]),
        HighlightingCase("declare const id: unique symbol", ["unique": .keyword, "symbol": .builtin]),
        HighlightingCase("interface Producer<out T> { next(): T }", ["out": .keyword, "next": .function]),
        HighlightingCase("type Draft = Partial<Omit<User, 'id'>>", [
            "Partial": .builtin, "Omit": .builtin, "'id'": .string
        ]),
        HighlightingCase("type Result = Awaited<ReturnType<typeof load>>", [
            "Awaited": .builtin, "ReturnType": .builtin, "typeof": .keyword, "load": .identifier
        ]),
        HighlightingCase("type Entries<T> = { [K in keyof T as Uppercase<K & string>]: T[K] }", [
            "keyof": .keyword, "as": .keyword, "Uppercase": .builtin, "string": .builtin
        ]),
        HighlightingCase("type Item<T> = T extends Array<infer U> ? U : never", [
            "extends": .keyword, "infer": .keyword, "Array": .builtin, "never": .builtin
        ]),
        HighlightingCase("const data = { id: 1 } as const satisfies Readonly<Record<string, number>>", [
            "as": .keyword, "satisfies": .keyword, "Readonly": .builtin, "Record": .builtin
        ]),
        HighlightingCase("await using file = openFile(); debugger;", [
            "await": .keyword, "using": .keyword, "file": .identifier, "debugger": .keyword
        ]),
        HighlightingCase("import type * as Model from './model'", [
            "type": .keyword, "as": .keyword, "Model": .className, "from": .keyword, "'./model'": .string
        ]),
        HighlightingCase("function check(x: unknown): asserts x is User {}", [
            "asserts": .keyword, "is": .keyword, "User": .className
        ]),
        HighlightingCase("const code = value as -1 | 0 | 1", [
            "as": .keyword, "-": .operator, "1": .number, "|": .operator
        ])
    ])
    func types(_ sample: HighlightingCase) throws {
        try sample.check(.typescript)
    }

    @Test("Grouped type operands and calls with the same spelling", arguments: [
        HighlightingCase("type E = readonly (string | number)[]", [
            "readonly": .keyword, "string": .builtin, "number": .builtin
        ]),
        HighlightingCase("type Element<A> = A extends readonly (infer T)[] ? T : never", [
            "readonly": .keyword, "infer": .keyword, "never": .builtin
        ]),
        HighlightingCase("const handlers: readonly (() => void) [ ] = []", [
            "readonly": .keyword, "=>": .operator, "void": .keyword
        ]),
        HighlightingCase("type Keys = keyof (User | Team)", ["keyof": .keyword]),
        HighlightingCase("const value = input as (A | B) satisfies (A | B)", [
            "as": .keyword, "satisfies": .keyword
        ]),
        HighlightingCase("function check(x: unknown): x is (A | B) { return isValid(x) }", [
            "is": .keyword, "isValid": .function
        ]),
        HighlightingCase("type Guard = (object: unknown) => object is (A | B)", ["is": .keyword]),
        HighlightingCase("const previous = value; is(previous)", ["is": .function]),
        HighlightingCase("const value = readonly(input)[0]", ["readonly": .function, "0": .number]),
        HighlightingCase("const ok = is(readonly())", ["is": .function, "readonly": .function])
    ])
    func groupedTypes(_ sample: HighlightingCase) throws {
        try sample.check(.typescript)
    }

    @Test("Fields, methods and contextual names retain their roles", arguments: [
        HighlightingCase("interface User { readonly type?: string; name: string; default?: boolean }", [
            "readonly": .keyword, "type": .property, "name": .property, "default": .property, "?": .operator
        ]),
        HighlightingCase("class View extends Base { @tracked override accessor café!: number }", [
            "@tracked": .attribute, "override": .keyword, "accessor": .keyword, "café": .property, "!": .operator
        ]),
        HighlightingCase("interface Model { get?(): string; set(value: string): void }", [
            "get": .function, "set": .function, "value": .identifier, "void": .keyword
        ]),
        HighlightingCase("class User { get name(): string { return this.#name } }", [
            "get": .keyword, "name": .function, "this": .keyword, "#name": .property
        ]),
        HighlightingCase("function is(value: unknown): value is string { return typeof value === 'string' }", [
            "is": .function, "value": .identifier, "unknown": .builtin, "===": .operator
        ]),
        HighlightingCase("const out = item?.default ?? global; console.log(out)", [
            "out": .identifier, "default": .property, "global": .identifier, "console": .builtin, "log": .function
        ]),
        HighlightingCase("function select(type?: string) { return type ? first : last }", [
            "type": .identifier, "first": .identifier, "last": .identifier
        ]),
        HighlightingCase("type Event<T> = { kind: string, default?: boolean, payload: T }", [
            "kind": .property, "default": .property, "payload": .property
        ]),
        HighlightingCase("interface Store { put(key: string,\r\nvalue: T): void\r\nsize: number }", [
            "key": .identifier, "value": .identifier, "size": .property
        ]),
        HighlightingCase("class User { declare name: string; constructor(readonly id: number) {} }", [
            "declare": .keyword, "name": .property, "constructor": .keyword, "id": .property
        ]),
        HighlightingCase("class Session { private active = true; readonly attempts = 0 }", [
            "private": .keyword, "active": .property, "true": .boolean, "readonly": .keyword, "attempts": .property
        ]),
        HighlightingCase("interface Cache { delete(key: string): boolean; default(): Item }", [
            "delete": .function, "key": .identifier, "boolean": .builtin, "default": .function
        ]),
        HighlightingCase("function adjust(n: number) { if (n > 0) { return (n + 1) } }", [
            "if": .keyword, "return": .keyword, "n": .identifier
        ])
    ])
    func members(_ sample: HighlightingCase) throws {
        try sample.check(.typescript)
    }

    @Test("A type keyword can also be a local or a property")
    func typeRoles() throws {
        let source = "const type = request?.type; type alias = typeof type;"
        let code = try HighlightingCase(source, [:]).highlighted(.typescript)
        #expect(code.tokens.filter { source[$0.range] == "type" }.map(\.kind) == [
            .identifier, .property, .keyword, .identifier
        ])
        #expect(code.tokens.first { source[$0.range] == "request" }?.kind == .identifier)
        #expect(code.tokens.first { source[$0.range] == "alias" }?.kind == .className)
    }

    @Test("Type arguments on calls do not hide nearby expressions", arguments: [
        HighlightingCase("const value = parse<Result<User>>(text)", [
            "parse": .function, "Result": .className, "User": .className, "text": .identifier
        ]),
        HighlightingCase("cache?.get<Record<'a>b', number>>(key)", [
            "get": .function, "Record": .builtin, "'a>b'": .string, "key": .identifier
        ]),
        HighlightingCase("const convert = make<(v: T) => Promise<U>>()", [
            "make": .function, "=>": .operator, "Promise": .builtin
        ]),
        HighlightingCase("items.map<\r\n/* > */ Résumé\r\n>(format)", [
            "map": .function, "/* > */": .comment, "Résumé": .className, "format": .identifier
        ]),
        HighlightingCase("interface Cache { get<K extends keyof T>(key: K): T[K] }", [
            "get": .function, "keyof": .keyword, "key": .identifier
        ]),
        HighlightingCase("const box = new Box<User>(); const list = new Array<number>()", [
            "Box": .className, "Array": .builtin, "number": .builtin
        ]),
        HighlightingCase("const ok = count < limit && total >> 2 > 0", [
            "count": .identifier, "<": .operator, ">>": .operator, ">": .operator
        ]),
        HighlightingCase("const read = parse<User>; const pending = cache.get<Partial<T>", [
            "parse": .identifier, "pending": .identifier, "get": .property, "Partial": .builtin
        ]),
        HighlightingCase("interface Store { load?<T>(key: string): T }", [
            "load": .function, "?": .operator, "key": .identifier
        ]),
        HighlightingCase("const result = lookup?.<User>(key)", [
            "lookup": .function, "?.": .operator, "User": .className
        ]),
        HighlightingCase("const ready = value < limit && count > (sum / 2)", [
            "value": .identifier, "count": .identifier, "&&": .operator, "/": .operator
        ]),
        HighlightingCase("const fetch = async <T>(x: T): Promise<T> => x", [
            "async": .keyword, "x": .identifier, "Promise": .builtin, "=>": .operator
        ])
    ])
    func genericCalls(_ sample: HighlightingCase) throws {
        try sample.check(.typescript)
    }

    @Test("TypeScript uses JavaScript literal boundaries", arguments: [
        HighlightingCase("const mean = total! / count; const pattern: RegExp = /a[b/]+/gi", [
            "!": .operator, "/": .operator, "count": .identifier, "RegExp": .builtin, "/a[b/]+/gi": .regex
        ]),
        HighlightingCase("const $π: number = Math.round(1.e3); const mask = 0xffn", [
            "$π": .identifier, "Math": .builtin, "round": .function, "1.e3": .number, "0xffn": .number
        ]),
        HighlightingCase(#"type Key<T extends string> = `id:${T}\`suffix`"#, [
            "`id:": .string, "${": .operator, "T": .className, "}": .operator, #"\`suffix`"#: .string
        ])
    ])
    func literalBoundaries(_ sample: HighlightingCase) throws {
        try sample.check(.typescript)
    }
}
