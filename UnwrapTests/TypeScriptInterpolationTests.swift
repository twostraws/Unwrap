//
//  TypeScriptInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("TypeScript template literals and template literal types")
struct TypeScriptInterpolationTests {
    @Test("TypeScript operators and type arguments inside template literal types", arguments: [
        HighlightingCase("type Events<T> = { [K in keyof T as `on${Capitalize<string & K>}`]: T[K] }", [
            "`on": .string, "${": .operator, "Capitalize": .builtin, "string": .builtin, "&": .operator,
            ">": .operator, "}": .operator, "`": .string
        ]),
        HighlightingCase("type ID<T> = T extends `id:${infer N extends number}` ? N : never", [
            "`id:": .string, "infer": .keyword, "number": .builtin, "?": .operator, "never": .builtin
        ]),
        HighlightingCase("type Route = `/${'users' | 'teams'}/${number}`", [
            "`/": .string, "'users'": .string, "|": .operator, "'teams'": .string, "/": .string, "number": .builtin
        ]),
        HighlightingCase("type Key<T> = `k:${T extends `id:${infer N extends number}` ? N : 0}!`", [
            "`k:": .string, "`id:": .string, "infer": .keyword, "number": .builtin, "0": .number, "!`": .string
        ]),
        HighlightingCase(#"type Path = `\\${number}`"#, [
            #"`\\"#: .string, "${": .operator, "number": .builtin, "}": .operator
        ]),
        HighlightingCase("type PartialKey = `change:${Uppercase<keyof Model", [
            "`change:": .string, "${": .operator, "Uppercase": .builtin, "keyof": .keyword, "Model": .className
        ])
    ])
    func typeExpressions(_ sample: HighlightingCase) throws {
        try sample.check(.typescript)
    }

    @Test("Adjacent type substitutions have separate boundaries and scopes")
    func adjacentTypes() throws {
        let source = "`x${string}${number}y`"
        let code = try HighlightingCase(source, [:]).highlighted(.typescript)
        #expect(code.tokens.map { String(source[$0.range]) } == [
            "`x", "${", "string", "}", "${", "number", "}", "y`"
        ])
        #expect(code.tokens.map(\.kind) == [
            .string, .operator, .builtin, .operator, .operator, .builtin, .operator, .string
        ])
        for token in code.tokens {
            let scopes = token.kind == .string ? ["source.typescript", "string"]
                : ["source.typescript", "interpolation", token.kind.rawValue]
            #expect(token.scopes == scopes)
        }
    }

    @Test("Typed runtime expressions retain their grammar and resume the surrounding template", arguments: [
        HighlightingCase("const title = `User ${cache.get<User>(id)?.name ?? 'unknown'}!`", [
            "`User ": .string, "get": .function, "User": .className, "?.": .operator,
            "name": .property, "??": .operator, "'unknown'": .string, "!`": .string
        ]),
        HighlightingCase("const text = `${((n: number): string => String(n + 1))(2)}px`", [
            "number": .builtin, "string": .builtin, "=>": .operator, "String": .builtin, "1": .number,
            "2": .number, "px`": .string
        ]),
        HighlightingCase("const text = `${show({ id: 1, text: '}' } satisfies User) /* } */}!`", [
            "show": .function, "id": .property, "'}'": .string, "satisfies": .keyword, "User": .className,
            "/* } */": .comment, "!`": .string
        ]),
        HighlightingCase("const text = `${total! / count} items`; done()", [
            "total": .identifier, "!": .operator, "/": .operator, "count": .identifier,
            " items`": .string, "done": .function
        ]),
        HighlightingCase("const text = `${/[}]/u.test(input as string)} left`", [
            "/[}]/u": .regex, "test": .function, "as": .keyword, "string": .builtin, " left`": .string
        ]),
        HighlightingCase("const text = `été ${\r\n$π?.label ?? // }\r\n'Δ'\r\n} fin`; next(1)", [
            "`été ": .string, "$π": .identifier, "label": .property, "// }": .comment, "'Δ'": .string,
            " fin`": .string, "next": .function, "1": .number
        ]),
        HighlightingCase(#"const text = `\${fake} ${real as string}`"#, [
            #"`\${fake} "#: .string, "real": .identifier, "as": .keyword, "string": .builtin
        ]),
        HighlightingCase("const plain = '${count as number}'", ["'${count as number}'": .string])
    ])
    func runtimeExpressions(_ sample: HighlightingCase) throws {
        try sample.check(.typescript)
    }

    @Test("Nested templates preserve each interpolation scope and return to ordinary code")
    func nestedScopes() throws {
        let source = "`outer ${`inner ${format<number>(1)}!`} tail`; done()"
        let code = try HighlightingCase(source, [:]).highlighted(.typescript)
        let expectedByDepth: [[String: SyntaxTokenKind]] = [
            ["`outer ": .string, " tail`": .string, "done": .function],
            ["`inner ": .string, "!`": .string],
            ["format": .function, "number": .builtin, "1": .number]
        ]
        for (depth, expected) in expectedByDepth.enumerated() {
            for (text, kind) in expected {
                let token = try #require(code.tokens.first { source[$0.range] == text })
                #expect(token.kind == kind)
                #expect(token.scopes.count { $0 == "interpolation" } == depth)
            }
        }
        let boundaries = code.tokens.filter { ["${", "}"].contains(source[$0.range]) }
        #expect(boundaries.map { $0.scopes.count { $0 == "interpolation" } } == [1, 2, 2, 1])
    }
}
