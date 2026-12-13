//
//  YAMLHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("YAML highlighting")
struct YAMLHighlightingRegressionTests {
    @Test("Mapping keys take priority over scalar types", arguments: [
        HighlightingCase("on: push\nnull: yes\n404: missing", ["on": .attribute, "null": .attribute, "404": .attribute, "yes": .boolean]),
        HighlightingCase("- app.example/name: client\n  build number : 5", ["app.example/name": .attribute, "build number": .attribute, "5": .number]),
        HighlightingCase("café 日本語: 有効\r\nfoo:bar: value", ["café 日本語": .attribute, "有効": .string, "foo:bar": .attribute]),
        HighlightingCase("'it''s here': false\n\"a:b\": 12", ["'it''s here'": .attribute, "\"a:b\"": .attribute, "false": .boolean]),
        HighlightingCase("? an explicit key\n: value", ["?": .operator, "an explicit key": .attribute, ":": .operator, "value": .string]),
        HighlightingCase("empty:\r\nnext:\ttrue", ["empty": .attribute, "next": .attribute, "true": .boolean])
    ])
    func keys(_ sample: HighlightingCase) throws {
        try sample.check(.yaml)
    }

    @Test("Plain scalars keep embedded punctuation and stop at separated comments", arguments: [
        HighlightingCase("link: https://example.org:8080/a#part # note", ["https://example.org:8080/a#part": .string, "# note": .comment]),
        HighlightingCase("image: ghcr.io/org/site:1.2.3\nports: 8080:80", ["ghcr.io/org/site:1.2.3": .string, "8080:80": .string]),
        HighlightingCase("title: it's \"true\", isn't it?\t# yes", ["it's \"true\", isn't it?": .string, "# yes": .comment]),
        HighlightingCase("- --verbose\n- ?query\n- :name\n- ---draft", ["-": .operator, "--verbose": .string, "?query": .string, ":name": .string, "---draft": .string]),
        HighlightingCase("name: C# developer\nrelease: 2025-05-12", ["C# developer": .string, "2025-05-12": .string]),
        HighlightingCase("message: we said\n  true today\nend: off", ["we said\n  true today": .string, "end": .attribute, "off": .boolean]),
        HighlightingCase("run: echo ${{ github.ref }} | cat", ["echo ${{ github.ref }} | cat": .string])
    ])
    func plainScalars(_ sample: HighlightingCase) throws {
        try sample.check(.yaml)
    }

    @Test("Flow collections, quotation and scalar types", arguments: [
        HighlightingCase("{\"active\":true, 'count':2, data: [x, {ok: NO}]}", ["{": .operator, "\"active\"": .attribute, "true": .boolean, "'count'": .attribute, "2": .number, "x": .string, "ok": .attribute, "NO": .boolean, "}": .operator]),
        HighlightingCase("tags: [one:two, https://site/a#b, # note\n  last]", ["one:two": .string, "https://site/a#b": .string, "# note": .comment, "last": .string]),
        HighlightingCase("values: [-12, +3.0e-4, .5, 4., 0o755, 0xCAFE]", ["-12": .number, "+3.0e-4": .number, ".5": .number, "4.": .number, "0o755": .number, "0xCAFE": .number]),
        HighlightingCase("legacy: [0b1010, 1_000, 12_, 0b102]", ["0b1010": .number, "1_000": .number, "12_": .string, "0b102": .string]),
        HighlightingCase("[.NaN, -.Inf, +.INF, ~, Null, YES, OFF]", [".NaN": .number, "-.Inf": .number, "+.INF": .number, "~": .keyword, "Null": .keyword, "YES": .boolean, "OFF": .boolean]),
        HighlightingCase("[1.2.3, 12ms, 2e, 0x, trueish, null value]", ["1.2.3": .string, "12ms": .string, "2e": .string, "0x": .string, "trueish": .string, "null value": .string]),
        HighlightingCase(##"s: ["a\"#b", 'can''t: #', "true"] # end"##, [##""a\"#b""##: .string, "'can''t: #'": .string, "\"true\"": .string, "# end": .comment]),
        HighlightingCase("a: \"first\r\n  # second\"\r\nb: 'third\n  fourth'", ["\"first\r\n  # second\"": .string, "'third\n  fourth'": .string]),
        HighlightingCase("title: \"half written\nnext: true", ["\"half written": .string, "next": .attribute, "true": .boolean]),
        HighlightingCase("broken: [partial\n---\nscript: |\n  # text", ["partial": .string, "---": .operator, "script": .attribute, "  # text": .string])
    ])
    func collectionsAndScalars(_ sample: HighlightingCase) throws {
        try sample.check(.yaml)
    }

    @Test("Block scalars protect their contents and stop at dedent", arguments: [
        HighlightingCase("script: |\n  #!/bin/sh\n  key: true\nnext: false", ["|": .operator, "  #!/bin/sh\n  key: true": .string, "next": .attribute, "false": .boolean]),
        HighlightingCase("message: >- # folded\r\n  café\r\n\r\n    # text\r\n# done", [">-": .operator, "# folded": .comment, "  café\r\n\r\n    # text": .string, "# done": .comment]),
        HighlightingCase("steps:\n  - run: |2-\n        extra\n      normal\n    shell: bash", ["|2-": .operator, "        extra\n      normal": .string, "shell": .attribute]),
        HighlightingCase("- >+2\n    first\n  second\n- true", [">+2": .operator, "    first\n  second": .string, "true": .boolean]),
        HighlightingCase("items:\n  - run: |\n      x: 1\n    shell: bash\n  - on", ["      x: 1": .string, "shell": .attribute, "on": .boolean]),
        HighlightingCase("message:\n  |\n  text\nnext: null", ["  text": .string, "next": .attribute, "null": .keyword]),
        HighlightingCase("outer:\n  nested:\n    # heading\n    |2\n    # body\n  ok: true", ["# heading": .comment, "|2": .operator, "    # body": .string, "ok": .attribute]),
        HighlightingCase("empty: |-\nnext: >\n  text", ["|-": .operator, "next": .attribute, ">": .operator, "  text": .string]),
        HighlightingCase("--- |+\n  'text' # kept\n...\n---\nsecond: yes", ["---": .operator, "|+": .operator, "  'text' # kept": .string, "...": .operator, "second": .attribute, "yes": .boolean])
    ])
    func blocks(_ sample: HighlightingCase) throws {
        try sample.check(.yaml)
    }

    @Test("Directives, tags, anchors and aliases", arguments: [
        HighlightingCase("%YAML 1.2 # version\n---\nkey: value", ["%YAML": .directive, "1.2": .number, "# version": .comment, "---": .operator]),
        HighlightingCase("\u{feff}---\r\nname: café\r\n...", ["---": .operator, "name": .attribute, "café": .string, "...": .operator]),
        HighlightingCase("%TAG !e! tag:example.org,2025:\n--- !e!Object", ["%TAG": .directive, "!e!": .tag, "tag:example.org,2025:": .tag, "!e!Object": .tag]),
        HighlightingCase("base: &base-config {enabled: on}\ncopy: {<<: *base-config}", ["&base-config": .variable, "enabled": .attribute, "on": .boolean, "<<": .attribute, "*base-config": .variable]),
        HighlightingCase("- !include folder/file.yml\n- !!str '123'", ["!include": .tag, "folder/file.yml": .string, "!!str": .tag, "'123'": .string]),
        HighlightingCase("codes: [!!str 123, !!str &label true, false]", ["!!str": .tag, "123": .string, "&label": .variable, "true": .string, "false": .boolean]),
        HighlightingCase("value: !<tag:example.com,2025:Type> &id [*earlier, !local test]", ["!<tag:example.com,2025:Type>": .tag, "&id": .variable, "*earlier": .variable, "!local": .tag])
    ])
    func properties(_ sample: HighlightingCase) throws {
        try sample.check(.yaml)
    }

    @Test("The same text can be a key, a value and block content")
    func repeatedBoolean() throws {
        let sample = HighlightingCase("true: true\ntext: |\n  true # literal\n# done", [:])
        let code = try sample.highlighted(.yaml)
        #expect(code.tokens.map(\.kind) == [.attribute, .operator, .boolean, .attribute, .operator, .operator, .string, .comment])
        #expect(code.tokens.map { String(code.source[$0.range]) } == ["true", ":", "true", "text", ":", "|", "  true # literal", "# done"])
    }
}
