//
//  KotlinHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Kotlin highlighting in context")
struct KotlinHighlightingRegressionTests {
    @Test("Numeric suffixes and neighboring names", arguments: [
        HighlightingCase("1u, 2U, 0xFFuL, 0b1010UL, 1_000L", [
            "1u": .number, "2U": .number, "0xFFuL": .number, "0b1010UL": .number, "1_000L": .number
        ]),
        HighlightingCase("1.5e-3F + 2f + 3.0.toFloat()", [
            "1.5e-3F": .number, "2f": .number, "3.0": .number, "toFloat": .function
        ]),
        HighlightingCase("1d 2D 3l 4ul 5Ul 6until", [
            "1": .number, "d": .identifier, "2": .number, "D": .className, "3": .number, "l": .identifier,
            "4": .number, "ul": .identifier, "5": .number, "Ul": .className, "6": .number, "until": .identifier
        ])
    ])
    func numbers(_ sample: HighlightingCase) throws {
        try sample.check(.kotlin)
    }

    @Test("Kotlin operators consume only their own spelling", arguments: [
        HighlightingCase("val name = user?.name ?: fallback!!", [
            "?.": .operator, "name": .property, "?:": .operator, "!!": .operator
        ]),
        HighlightingCase("if (index !in 1..<10 && obj !is User) return obj as? String", [
            "!in": .operator, "1": .number, "..<": .operator, "10": .number, "!is": .operator, "as?": .operator
        ]),
        HighlightingCase("if (!inside || !isOpen) items[0..2]", [
            "!": .operator, "inside": .identifier, "isOpen": .identifier, "0": .number, "..": .operator, "2": .number
        ]),
        HighlightingCase("val nested: List<List<UInt>> = emptyList()", [
            ">": .operator, "UInt": .builtin, "emptyList": .function
        ])
    ])
    func operators(_ sample: HighlightingCase) throws {
        try sample.check(.kotlin)
    }

    @Test("Escaped names include their backticks", arguments: [
        HighlightingCase("fun `reads an empty file`() = true", ["`reads an empty file`": .function, "true": .boolean]),
        HighlightingCase("val `when` = user?.`class`", ["`when`": .identifier, "`class`": .property]),
        HighlightingCase("mock.`when`(result).thenReturn(false)", ["`when`": .function, "thenReturn": .function]),
        HighlightingCase("class `café au lait`(val μ: Int)", ["`café au lait`": .className, "μ": .identifier]),
        HighlightingCase("val `incomplete name\r\nval done = 42", ["`incomplete name": .identifier, "done": .identifier, "42": .number])
    ])
    func escapedNames(_ sample: HighlightingCase) throws {
        try sample.check(.kotlin)
    }

    @Test("Kotlin declaration modifiers and ordinary uses", arguments: [
        HighlightingCase("annotation class Note(val value: String)", [
            "annotation": .keyword, "Note": .className, "value": .identifier, "String": .className
        ]),
        HighlightingCase("@JvmInline value class UserId(val id: ULong)", [
            "@JvmInline": .attribute, "value": .keyword, "UserId": .className, "ULong": .builtin
        ]),
        HighlightingCase("data object Empty : Item", ["data": .keyword, "object": .keyword, "Empty": .className]),
        HighlightingCase("abstract class Store { abstract fun size(): Int }", ["abstract": .keyword, "size": .function]),
        HighlightingCase("class Box { companion /* factory */ object { init { register() } } }", [
            "companion": .keyword, "object": .keyword, "init": .keyword, "register": .function
        ]),
        HighlightingCase("typealias callback = (Int) -> Unit", ["callback": .className, "->": .operator]),
        HighlightingCase("val file = input.data; output.set(file)", ["file": .identifier, "data": .property, "set": .function]),
        HighlightingCase("fun get(key: String) = table.get(key)", ["get": .function, "key": .identifier]),
        HighlightingCase("var count = 0\n    get() = field\n    set(value) { field = value }", [
            "get": .keyword, "set": .keyword, "field": .keyword, "value": .identifier
        ]),
        HighlightingCase("val open = reader.open(); println(open)", ["open": .identifier, "println": .function])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.kotlin)
    }

    @Test("The same spelling can be a modifier, parameter, member or reference")
    func dataRoles() throws {
        let source = "data class Reply(val data: String) { fun text() = data }\nval data = reply?.data"
        let result = try HighlightingCase(source, [:]).highlighted(.kotlin)
        #expect(result.tokens.filter { source[$0.range] == "data" }.map(\.kind) == [
            .keyword, .identifier, .identifier, .identifier, .property
        ])
    }

    @Test("A name spelled field only denotes backing storage inside accessors", arguments: [
        ("fun parse(field: String) = field.trim()", [SyntaxTokenKind.identifier, .identifier]),
        ("fields.map { field -> field.trim() }", [.identifier, .identifier]),
        ("val field = readLine(); if (field != null) println(field)", [.identifier, .identifier, .identifier]),
        ("var text = \"\"\n    set(value) { field = value.trim() }\nprintln(field)", [.keyword, .identifier]),
        ("var title = \"\"\n    get() = field.trim()\nfun parse(field: String) = field", [.keyword, .identifier, .identifier]),
        ("var title = \"\"\n    get() { return field }\n    set(value) { if (field != value) { field = value } }", [.keyword, .keyword, .keyword]),
        ("var name = \"\"\n    get() = user.field ?: field", [.property, .keyword])
    ])
    func backingFields(source: String, expected: [SyntaxTokenKind]) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.kotlin)
        #expect(result.tokens.filter { source[$0.range] == "field" }.map(\.kind) == expected)
    }

    @Test("Trailing lambdas and generic calls respect nearby type names", arguments: [
        HighlightingCase("items?.filter { it.enabled }?.map { it.id }", [
            "filter": .function, "enabled": .property, "map": .function, "id": .property
        ]),
        HighlightingCase("val answer by lazy { load() }", ["by": .keyword, "lazy": .function, "load": .function]),
        HighlightingCase("items.map /* normalized */ { it.trim() }", ["map": .function, "/* normalized */": .comment]),
        HighlightingCase("val original = get(); set(original)", ["get": .function, "set": .function]),
        HighlightingCase("@Composable fun Header() { Column { Text(title) } }", [
            "@Composable": .attribute, "Header": .function, "Column": .function, "Text": .function
        ]),
        HighlightingCase("val cache = mutableMapOf<String, List<Int>>()", [
            "mutableMapOf": .function, "String": .className, "Int": .builtin
        ]),
        HighlightingCase("stream.filterIsInstance<User>().forEach { print(it) }", [
            "filterIsInstance": .function, "User": .className, "forEach": .function
        ]),
        HighlightingCase("class Child : Parent { fun name(): String { return text } }", [
            "Child": .className, "Parent": .className, "String": .className, "name": .function
        ]),
        HighlightingCase("val type = User::class\r\nprintln(type)", [
            "User": .className, "::": .operator, "class": .keyword, "println": .function
        ]),
        HighlightingCase("val ok = left < right && other > (value + 1)", [
            "left": .identifier, "right": .identifier, "other": .identifier, "&&": .operator
        ])
    ])
    func calls(_ sample: HighlightingCase) throws {
        try sample.check(.kotlin)
    }

    @Test("Annotations and labeled control flow", arguments: [
        HighlightingCase(#"@file:JvmName("Tools")"#, ["@file:JvmName": .attribute, #""Tools""#: .string]),
        HighlightingCase("@get:org.example.Visible val size = 3", ["@get:org.example.Visible": .attribute, "size": .identifier]),
        HighlightingCase("@kotlin.Deprecated(message = reason) fun old() {}", ["@kotlin.Deprecated": .attribute, "old": .function]),
        HighlightingCase("outer@ for (i in indices) continue@outer", [
            "outer@": .identifier, "continue": .keyword, "@outer": .identifier
        ]),
        HighlightingCase("items.forEach { if (it == null) return@forEach }", [
            "forEach": .function, "return": .keyword, "@forEach": .identifier
        ]),
        HighlightingCase("this@Outer.size", ["this": .keyword, "@Outer": .identifier, "size": .property])
    ])
    func annotationsAndLabels(_ sample: HighlightingCase) throws {
        try sample.check(.kotlin)
    }

    @Test("Template boundaries leave the outer literal and following call intact", arguments: [
        (#""Hello, ${name ?: "world"}!""#, ["\"Hello, ", "!\""]),
        (#""${items.joinToString(", ") { "${it.id}: ${it.name}" }}""#, ["\"", "\""]),
        (#""${if (key == '}') "}" else "{"}""#, ["\"", "\""]),
        ("\"${when (\nval e = load()\n) { else -> \"$e\" }}\"", ["\"", "\""]),
        (#""${read(/* } /* nested */ " */ "λ")}""#, ["\"", "\""]),
        ("\"${read( // }\r\n  \"ok\")}\"", ["\"", "\""]),
        (#""${`a}b` ?: "fallback"}""#, ["\"", "\""]),
        (#""\${literal} \"quoted\" ${name}""#, [#""\${literal} \"quoted\" "#, "\""]),
        (#""""first "quoted"""""#, [#""""first "quoted"""""#]),
        (#""""start ${read("""raw""")} end""""#, ["\"\"\"start ", " end\"\"\""]),
        ("$$\"\"\"${literal}\r\n$${read(\"\"\"raw\"\"\")}\"\"\"", ["$$\"\"\"${literal}\r\n", "\"\"\""])
    ])
    func templates(literal: String, segments: [String]) throws {
        let source = "val message = " + literal + ".trim()"
        let result = try HighlightingCase(source, [:]).highlighted(.kotlin)
        let outer = result.tokens.filter { !$0.scopes.contains("interpolation") }
        #expect(outer.filter { $0.kind == .string }.map { String(source[$0.range]) } == segments)
        let call = try #require(outer.last)
        #expect(call.kind == .function)
        #expect(source[call.range] == "trim")
    }

    @Test("Script headers, KDoc and incomplete lines", arguments: [
        HighlightingCase("#!/usr/bin/env kotlin\r\nprintln(42)", ["#!/usr/bin/env kotlin": .comment, "println": .function]),
        HighlightingCase("/** Details /* nested */ */\n/// Divider\nfun f() = 1", [
            "/** Details /* nested */ */": .documentationComment, "/// Divider": .comment, "f": .function
        ]),
        HighlightingCase("val text = \"unfinished\\\r\nval result = 42", [
            "\"unfinished\\": .string, "result": .identifier, "42": .number
        ]),
        HighlightingCase(#"val quote = '\''; val symbol = 'Ω'; val tab = '\t'"#, [
            #"'\''"#: .string, "'Ω'": .string, #"'\t'"#: .string
        ]),
        HighlightingCase("val rune = '\\\r\nval result = 42", [
            "'\\": .string, "result": .identifier, "42": .number
        ]),
        HighlightingCase("val message = \"start ${name\r\nval next = true", [
            "\"start ": .string, "${": .operator, "name": .identifier, "next": .identifier, "true": .boolean
        ])
    ])
    func recovery(_ sample: HighlightingCase) throws {
        try sample.check(.kotlin)
    }
}
