//
//  GraphQLHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("GraphQL highlighting regressions")
struct GraphQLHighlightingRegressionTests {
    @Test("Selections, fragments and operation headers assign names by role", arguments: [
        HighlightingCase("query Viewer { self: viewer { id name } }", ["query": .keyword, "Viewer": .function, "self": .property, "viewer": .property, "id": .property, "name": .property]),
        HighlightingCase("mutation save($input: change!) { update(input: $input) { type } }", ["mutation": .keyword, "save": .function, "$input": .variable, "change": .className, "update": .function, "input": .property, "type": .property]),
        HighlightingCase("subscription events { event @skip(if: false) { on } }", ["subscription": .keyword, "events": .function, "@skip": .directive, "if": .property, "false": .boolean, "on": .property]),
        HighlightingCase("{ query mutation fragment schema true false null ID }", ["query": .property, "mutation": .property, "fragment": .property, "schema": .property, "true": .property, "false": .property, "null": .property, "ID": .property]),
        HighlightingCase("{ __schema { types { name } } __type(name: \"Foo\") { __typename } }", ["__schema": .builtin, "__type": .builtin, "__typename": .builtin, "types": .property]),
        HighlightingCase("fragment card on product { ...Details ... on book { title } }", ["fragment": .keyword, "card": .function, "on": .keyword, "product": .className, "...": .operator, "Details": .function, "book": .className, "title": .property]),
        HighlightingCase("{ ... @defer { id } ... # spread\r\nquery @include(if: $ok) }", ["@defer": .directive, "id": .property, "# spread": .comment, "query": .function, "@include": .directive, "$ok": .variable]),
        HighlightingCase("\u{FEFF}{ alias: find # café\r\n (limit: 2), other }", ["alias": .property, "find": .function, "# café": .comment, "limit": .property, "2": .number, "other": .property]),
        HighlightingCase("{ read(values: [false } query Next { id }", ["false": .boolean, "query": .keyword, "Next": .function, "id": .property])
    ])
    func operations(_ sample: HighlightingCase) throws {
        try sample.check(.graphql)
    }

    @Test("Argument values and variable declarations can contain nested lists and objects", arguments: [
        HighlightingCase("query Q($_ids2: [[id!]!]! = [[1, -2]]) { nodes(ids: $_ids2) { id } }", ["$_ids2": .variable, "id": .className, "-2": .number, "!": .operator, "ids": .property]),
        HighlightingCase("{ results(input: { type: BOOK, order: [asc, DESC], filter: { on: true }, after: null }) { total } }", ["input": .property, "type": .property, "BOOK": .identifier, "DESC": .identifier, "asc": .identifier, "on": .property, "true": .boolean, "null": .keyword, "total": .property]),
        HighlightingCase("query ($q: filter = { tags: [A, B], active: false }) @cache(scope: PUBLIC) { list }", ["filter": .className, "tags": .property, "A": .identifier, "active": .property, "false": .boolean, "@cache": .directive, "PUBLIC": .identifier, "list": .property]),
        HighlightingCase("{ item(mode: query, enabled: TRUE, list: [false null, type, $_v]) }", ["query": .identifier, "TRUE": .identifier, "false": .boolean, "null": .keyword, "type": .identifier, "$_v": .variable]),
        HighlightingCase("query ($ # var\n key: ID) { value @ # flag\n include(if: $ key) }", ["$": .operator, "key": .variable, "ID": .className, "@": .operator, "include": .directive, "# flag": .comment])
    ])
    func arguments(_ sample: HighlightingCase) throws {
        try sample.check(.graphql)
    }

    @Test("Schema definitions distinguish type references from fields and values", arguments: [
        HighlightingCase("schema { query: root mutation: writes }", ["schema": .keyword, "query": .keyword, "root": .className, "mutation": .keyword, "writes": .className]),
        HighlightingCase("extend type article implements & node & dated { type: [kind!]! }", ["extend": .keyword, "type": .property, "article": .className, "implements": .keyword, "&": .operator, "node": .className, "dated": .className, "kind": .className]),
        HighlightingCase("interface catalog { items(first: Int = 10, after: cursor): [item!]! }", ["catalog": .className, "items": .function, "first": .property, "Int": .className, "after": .property, "cursor": .className, "item": .className]),
        HighlightingCase("input criteria { query: String, sort: direction = ASC, active: Boolean = true }", ["criteria": .className, "query": .property, "String": .className, "sort": .property, "direction": .className, "ASC": .identifier, "true": .boolean]),
        HighlightingCase("scalar isoDate @specifiedBy(url: \"urn:date\")\nunion result = | article | comment", ["isoDate": .className, "@specifiedBy": .directive, "url": .property, "union": .keyword, "result": .className, "|": .operator, "article": .className, "comment": .className]),
        HighlightingCase("enum status { NEW, type, OLD @deprecated(reason: \"old\") }", ["status": .className, "NEW": .identifier, "type": .identifier, "OLD": .identifier, "@deprecated": .directive, "reason": .property]),
        HighlightingCase("directive @auth(role: roleType = USER) repeatable on FIELD_DEFINITION | OBJECT", ["directive": .keyword, "@auth": .directive, "role": .property, "roleType": .className, "USER": .identifier, "repeatable": .keyword, "on": .keyword, "FIELD_DEFINITION": .builtin, "OBJECT": .builtin]),
        HighlightingCase("type T @auth(role: ADMIN) { item: id @meta(enabled: false) } query read { item }", ["@auth": .directive, "ADMIN": .identifier, "id": .className, "@meta": .directive, "false": .boolean, "read": .function, "item": .property])
    ])
    func schema(_ sample: HighlightingCase) throws {
        try sample.check(.graphql)
    }

    @Test("GraphQL string forms protect text and recover at the right delimiter", arguments: [
        HighlightingCase(##"{ get(text: "café \"#\" $id @tag \u{6C34}") }"##, [##""café \"#\" $id @tag \u{6C34}""##: .string]),
        HighlightingCase("\"\"\"Notes\r\n# 日本語 { $id }\r\n\"\"\" scalar stamp", ["\"\"\"Notes\r\n# 日本語 { $id }\r\n\"\"\"": .string, "stamp": .className]),
        HighlightingCase("\"\"\"a \\\\\"\"\" b\"\"\" type T { value: ID }", ["\"\"\"a \\\\\"\"\" b\"\"\"": .string, "type": .keyword, "value": .property, "ID": .className]),
        HighlightingCase("\"cut\\\r\n# next\r\nquery Good { id }", ["\"cut\\": .string, "# next": .comment, "query": .keyword, "Good": .function]),
        HighlightingCase("\"\u{301}café\u{2028}text\" # one\u{2029}two\rscalar key", ["\"\u{301}café\u{2028}text\"": .string, "# one\u{2029}two": .comment, "key": .className]),
        HighlightingCase("\"\"\"\u{301}first\n# last\u{600}\"\"\" scalar date", ["\"\"\"\u{301}first\n# last\u{600}\"\"\"": .string, "date": .className]),
        HighlightingCase("\"\"\"no closing\n# still text", ["\"\"\"no closing\n# still text": .string]),
        HighlightingCase("{ field(text: \"unfinished\\", ["field": .function, "text": .property, "\"unfinished\\": .string])
    ])
    func strings(_ sample: HighlightingCase) throws {
        try sample.check(.graphql)
    }

    @Test("Signs are part of GraphQL numbers and malformed values stay uncolored")
    func numbers() throws {
        let sample = HighlightingCase("{ data(values: [-0 -42 1.2 -0.2e-3 4E+2, 0xFF 1_000 01 2. .5 +2 3e- 12ms 99]) }", [:])
        let code = try sample.highlighted(.graphql)
        let numbers = code.tokens.filter { $0.kind == .number }
        #expect(numbers.map { code.source[$0.range] } == ["-0", "-42", "1.2", "-0.2e-3", "4E+2", "99"])
    }

    @Test("A single spelling can represent a keyword, operation, field, argument or enum")
    func contextualKeywords() throws {
        let sample = HighlightingCase("query query { query(query: query) { query } }", [:])
        let code = try sample.highlighted(.graphql)
        let names = code.tokens.filter { code.source[$0.range] == "query" }
        #expect(names.map(\.kind) == [.keyword, .function, .function, .property, .identifier, .property])
        #expect(code.tokens.filter { $0.kind == .operator }.map { code.source[$0.range] } == ["{", "(", ":", ")", "{", "}", "}"])
    }

    @Test("Incomplete variable and directive prefixes cannot consume punctuation, comments or digits")
    func partialNames() throws {
        let sample = HighlightingCase("{ item(x: $# comment\n) next(y: $9 z: $! a: ${value}) @9 @ok $_id }", [:])
        let code = try sample.highlighted(.graphql)
        let names = code.tokens.filter { [.variable, .directive, .comment].contains($0.kind) }
        #expect(names.map { code.source[$0.range] } == ["# comment", "@ok", "$_id"])
    }
}
