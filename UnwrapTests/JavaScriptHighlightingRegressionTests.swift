//
//  JavaScriptHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("JavaScript highlighting in context")
struct JavaScriptHighlightingRegressionTests {
    @Test("Switch clauses remain keywords without stealing object keys", arguments: [
        SyntaxLanguage.javascript, .jsx, .typescript, .tsx
    ])
    func switchClauses(_ language: SyntaxLanguage) throws {
        let source = """
        switch (select((n))) /* header */ {
          default: return { default: 0 };
          case (X): obj.case(); break;
          case 2: switch (value) { default: break; }
        }
        const config = { default: 1, case: 2 };
        """
        let code = try HighlightingCase(source, [:]).highlighted(language)
        #expect(code.tokens.filter { source[$0.range] == "default" }.map(\.kind) == [.keyword, .property, .keyword, .property])
        #expect(code.tokens.filter { source[$0.range] == "case" }.map(\.kind) == [.keyword, .function, .keyword, .property])
    }

    @Test("Regexes follow expressions that expect an operand", arguments: [
        HighlightingCase("return /* skip */ /a[b/c]+/giu", ["/* skip */": .comment, "/a[b/c]+/giu": .regex]),
        HighlightingCase("const pattern = // note\r\n/abc/dg", ["// note": .comment, "/abc/dg": .regex]),
        HighlightingCase("if (ready(item)) /ok/.test(text)", ["/ok/": .regex, "test": .function]),
        HighlightingCase("if ((total) / divisor > 1) /ok/.test(text)", ["divisor": .identifier, "/ok/": .regex]),
        HighlightingCase("for await (const item of stream) /x/.test(item)", ["of": .keyword, "/x/": .regex]),
        HighlightingCase("if (condition) { run() } /foo/.test(x)", ["/foo/": .regex, "test": .function]),
        HighlightingCase("try { doWork() } catch { handle() } /ok/.test(user);", ["/ok/": .regex, "test": .function]),
        HighlightingCase("try {} catch (e) {} finally /* clean */ { done() } /end/.exec(s)", ["/end/": .regex, "exec": .function]),
        HighlightingCase("while (next()) /* run */ /a/.exec(s)", ["/a/": .regex, "exec": .function]),
        HighlightingCase("const result = count / /x/.exec(value).length", ["/": .operator, "/x/": .regex]),
        HighlightingCase("const greater = n > /abc/.lastIndex", [">": .operator, "/abc/": .regex]),
        HighlightingCase("const found = ~/[0-9]/.test(s)", ["~": .operator, "/[0-9]/": .regex]),
        HighlightingCase("export default /word/gi", ["default": .keyword, "/word/gi": .regex]),
        HighlightingCase(#"const scan = () => /a\/b[\]/]/uy"#, [#"/a\/b[\]/]/uy"#: .regex]),
        HighlightingCase("const p = /incomplete\r\nlet later = 1", ["/incomplete": .regex, "later": .identifier]),
        HighlightingCase("const p = /bad\\\nconst later = 5", ["/bad\\": .regex, "later": .identifier])
    ])
    func regularExpressions(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }

    @Test("Expression tails use division even around comments and keyword-like names", arguments: [
        "obj.return / scale / total", "getValue() / count / total", "counter++ / count / total",
        "arr[0] /* note */ / count / total", "({ value: 1 }) / count / total",
        "data?.of / count / total", "value.if(x) / count / total", "amount /= count / total",
        "const of = value; of / count / total"
    ])
    func division(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.javascript)
        let operators = code.tokens.filter { $0.kind == .operator }.map { source[$0.range] }
        #expect(operators.suffix(2) == (source.hasPrefix("amount") ? ["/=", "/"] : ["/", "/"]))
        #expect(code.tokens.allSatisfy { $0.kind != .regex })
    }

    @Test("A parameter and its references can be named from")
    func fromParameter() throws {
        let source = "function f(from, to) { return from / to / 10; }"
        let code = try HighlightingCase(source, [:]).highlighted(.javascript)
        #expect(code.tokens.filter { source[$0.range] == "from" }.map(\.kind) == [.identifier, .identifier])
        #expect(code.tokens.filter { source[$0.range] == "/" }.map(\.kind) == [.operator, .operator])
    }

    @Test("Nested substitutions keep each literal segment intact", arguments: [
        (#"`outer ${`inner ${name}`} end`"#, ["`outer ", "`inner ", "`", " end`"]),
        (#"`a ${ok ? `yes` : `no`} b`"#, ["`a ", "`yes`", "`no`", " b`"]),
        (#"`${({ a: "}`", b: '`' }).a}`"#, ["`", #""}`""#, "'`'", "`"]),
        (#"`t ${value /* } ` */ + `n`}!`"#, ["`t ", "`n`", "!`"]),
        (#"`match ${/[`}]/.test(text) ? `a` : `b`}`"#, ["`match ", "`a`", "`b`", "`"]),
        (#"`i=${i++ / 20} and ${j-- / 5}`"#, ["`i=", " and ", "`"]),
        (#"`x${(() => { return /[`}]/.test(x) })()}`"#, ["`x", "`"]),
        (#"`escaped \${literal} \` ${price / 2}`"#, [#"`escaped \${literal} \` "#, "`"]),
        ("`a\r\n${value // `\r\n + `b`} c`", ["`a\r\n", "`b`", " c`"])
    ])
    func template(_ literal: String, _ strings: [String]) throws {
        let source = "const message = \(literal); next()"
        let code = try HighlightingCase(source, [:]).highlighted(.javascript)
        #expect(code.tokens.filter { $0.kind == .string }.map { String(source[$0.range]) } == strings)
        let last = try #require(code.tokens.last)
        #expect(source[last.range] == "next")
        #expect(last.scopes == ["source.javascript", "function"])
    }

    @Test("Partial nested templates terminate safely", arguments: [
        HighlightingCase("`head ${`nested", ["`head ": .string, "${": .operator, "`nested": .string]),
        HighlightingCase("`head ${`nested` +", ["`head ": .string, "${": .operator, "`nested`": .string, "+": .operator]),
        HighlightingCase("`head ${/* `", ["`head ": .string, "${": .operator, "/* `": .comment]),
        HighlightingCase("`head \\", ["`head \\": .string])
    ])
    func partialTemplate(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }

    @Test("Bindings, private names, object keys and calls use their local roles", arguments: [
        HighlightingCase("const $café = a$b + $0", ["$café": .identifier, "a$b": .identifier, "$0": .identifier]),
        HighlightingCase("$('button').on('click', fn)", ["$": .function, "on": .function]),
        HighlightingCase("class Box { #value; #read() { return this.#value } }", ["#value": .property, "#read": .function]),
        HighlightingCase("const get = () => 0; set(get())", ["get": .identifier, "set": .function]),
        HighlightingCase("from(items)", ["from": .function]),
        HighlightingCase("import { data } from 'source'", ["from": .keyword]),
        HighlightingCase("export * from /* module */ 'source'", ["from": .keyword]),
        HighlightingCase("class Bag { get size() { return 3 } }", ["get": .keyword, "size": .function]),
        HighlightingCase("for (const key of items) process(key)", ["of": .keyword, "process": .function]),
        HighlightingCase("const fn = async () => await run()", ["async": .keyword, "await": .keyword]),
        HighlightingCase("Promise.resolve(x).catch(log).finally(end)", ["Promise": .builtin, "catch": .function, "finally": .function]),
        HighlightingCase("items?.get(key)?.default", ["?.": .operator, "get": .function, "default": .property]),
        HighlightingCase("const item = store.get?.(key)", ["get": .function, "key": .identifier]),
        HighlightingCase("result = store?.[key] ?? read?.(value)", ["read": .function, "key": .identifier, "value": .identifier]),
        HighlightingCase("const view = html`<p>${name}</p>`", ["html": .function, "`<p>": .string, "name": .identifier, "</p>`": .string]),
        HighlightingCase(#"const raw = String.raw`\a`"#, ["String": .builtin, "raw": .function]),
        HighlightingCase("const cfg = { /* field */ default: 0, async: true }", ["default": .property, "async": .property]),
        HighlightingCase("const o = { default: 1, true: false, size: n }", ["default": .property, "true": .property, "false": .boolean, "size": .property]),
        HighlightingCase("const o = { ...props, get() { return this.JSON } }", ["props": .identifier, "get": .function, "JSON": .property]),
        HighlightingCase("const o = { key: ready ? yes : no }", ["key": .property, "yes": .identifier, "no": .identifier]),
        HighlightingCase("const box = new Widget()", ["Widget": .className]),
        HighlightingCase("const data = new Uint8Array(16); parseInt(n, 10)", ["Uint8Array": .builtin, "parseInt": .builtin]),
        HighlightingCase("#!/usr/bin/env node\r\nconsole.log(1)", ["#!/usr/bin/env node": .comment, "console": .builtin]),
        HighlightingCase("const value = ok ? .5 : .25", ["?": .operator, ".5": .number, ".25": .number]),
        HighlightingCase("const value = ok?.5:0", ["?": .operator, ".5": .number, ":": .operator]),
        HighlightingCase("1..toString() + 1.e4 + 0xffn", ["1.": .number, ".": .operator, "1.e4": .number, "0xffn": .number]),
        HighlightingCase("0xAB.constructor + 1_000n", ["0xAB": .number, "constructor": .property, "1_000n": .number])
    ])
    func roles(_ sample: HighlightingCase) throws {
        try sample.check(.javascript)
    }
}
