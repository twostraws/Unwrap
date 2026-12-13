//
//  CSharpHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("C# syntax highlighting")
struct CSharpHighlightingRegressionTests {
    @Test("Commas in declarations and expressions do not create properties", arguments: [
        "int a = 1, b = 2;",
        "class C { private int a = 1, b = 2; }",
        "void M() { int a = Load(1, 2), b = 3; }",
        "void M() { b = 3; }",
        "class C : Base { public new void M() { b = 2; } }",
        "for (int a = 0, b = 10; a < b; a++, b--) {}",
        "Widget a = new() { Name = text }, b = new();",
        "Call(first, b = 3);",
        "var items = new[] { b = 2, c = 3 };",
        "var p = new Item { Value = Call(first, b = 2) };"
    ])
    func localAssignments(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.cSharp)
        let names = code.tokens.filter { source[$0.range] == "b" }
        #expect(!names.isEmpty)
        #expect(names.allSatisfy { $0.kind == .identifier })
    }

    @Test("Object initializers keep their members across calls, comments and nested braces", arguments: [
        "var point = new Point { X = 1, Y = 2 };",
        "Point point = new() { X = F(), Y = 2 };",
        "var point = new { X = new { Id = 1 }, Y = 2 };",
        "var point = new Point<int>(F(1, 2)) { X = 1, /* next */ Y = 2 };",
        "var point = original with { X = 1, Y = 2 };",
        "var shape = new Shape { Center = { X = 1, Y = 2 } };",
        "var point = new Point { X = items?[0], Y = 2 };",
        "var point = new Point { X = new int?[] { 1 }, Y = 2 };",
        "var point = new Point { X = 1, Y /* next */ = 2 };"
    ])
    func initializerAssignments(_ source: String) throws {
        try HighlightingCase(source, ["X": .property, "Y": .property]).check(.cSharp)
    }

    @Test("Collection and index expressions contain calls, while attributes precede declarations", arguments: [
        HighlightingCase("await Task.WhenAll([Load(a), Load(b)]);", ["Load": .function]),
        HighlightingCase("Item[] items =\n[\n    Create(\"a\"),\n];", ["Create": .function]),
        HighlightingCase("var item = grid[r][Find(c)];", ["Find": .function]),
        HighlightingCase("var items =\n[Load()]", ["Load": .function]),
        HighlightingCase("Use([Build(values[k])], [Make(\"]\")]);", ["Build": .function, "Make": .function]),
        HighlightingCase("[First(\"]\"), Second] /* annotation */ public class Widget {}", ["First": .attribute, "Second": .attribute]),
        HighlightingCase("void Run([FromBody] Item item) {}", ["FromBody": .attribute]),
        HighlightingCase("[A][B] public void Run() {}", ["A": .attribute, "B": .attribute]),
        HighlightingCase("[assembly: AssemblyVersion(\"1.0.0.0\")]", ["AssemblyVersion": .attribute])
    ])
    func collectionCalls(_ sample: HighlightingCase) throws {
        try sample.check(.cSharp)
        let code = try sample.highlighted(.cSharp)
        #expect(!code.tokens.contains { $0.kind == .attribute && ["Load", "Create", "Find", "Build", "Make"].contains(code.source[$0.range]) })
    }

    @Test("Literal delimiters include prefixes and UTF-8 suffixes", arguments: [
        #""café\n"u8"#,
        #"@"C:\some ""quoted"" path"U8"#,
        "\"\"\"plain\"\"\"u8",
        "\"\"\"\"\r\nSELECT \"\"\" FROM docs\r\n\"\"\"\""
    ])
    func literals(_ literal: String) throws {
        try HighlightingCase("var text = \(literal); return true;", [
            literal: .string, "return": .keyword, "true": .boolean
        ]).check(.cSharp)
    }

    @Test("Interpolations handle nested literals, comments and multiline code before resuming", arguments: [
        HighlightingCase(#"$"Hello {names["given"] ?? "world"}!""#, [
            #"$"Hello "#: .string, "names": .identifier, #""given""#: .string, "??": .operator, #""world""#: .string, #"!""#: .string
        ]),
        HighlightingCase(#"$"{{escaped}} {new { Key = "}" }.Key}""#, [
            #"$"{{escaped}} "#: .string, "new": .keyword, #""}""#: .string, "Key": .property, "\"": .string
        ]),
        HighlightingCase(#"$"{Format('}', /* " */ $"inner {Read("key")}")}""#, [
            "Format": .function, "'}'": .string, #"/* " */"#: .comment, #"$"inner "#: .string, "Read": .function, #""key""#: .string
        ]),
        HighlightingCase("$\"{Read(// }\r\n\"key\")}\"", [
            "Read": .function, "// }": .comment, #""key""#: .string, "}": .operator, "\"": .string
        ]),
        HighlightingCase("$\"{count switch\r\n{ 1 => \"one\", _ => \"many\" }}\"", [
            "count": .identifier, "switch": .keyword, "1": .number, "=>": .operator, #""one""#: .string, #""many""#: .string, "}": .operator
        ]),
        HighlightingCase(#"$@"{root}\{Get("file")} ""copy""""#, [
            #"$@""#: .string, "root": .identifier, "\\": .string, "Get": .function, #""file""#: .string, #" ""copy""""#: .string
        ]),
        HighlightingCase(#"@$"{Get(@"a""b")}\dir""#, [
            #"@$""#: .string, "Get": .function, #"@"a""b""#: .string, #"\dir""#: .string
        ]),
        HighlightingCase(#"$"""Hello {Get("name")}""""#, [
            #"$"""Hello "#: .string, "Get": .function, #""name""#: .string, "\"\"\"": .string
        ]),
        HighlightingCase(#"$$"""{"name": "{{person["name"]}}"}""""#, [
            #"$$"""{"name": ""#: .string, "{{": .operator, "person": .identifier, #""name""#: .string, "}}": .operator, #""}""""#: .string
        ]),
        HighlightingCase("$$$\"\"\"\"\r\n{{literal}} {{{Format(\"\"\"abc\"\"\")}}}\r\n\"\"\"\"", [
            "$$$\"\"\"\"\r\n{{literal}} ": .string, "{{{": .operator, "Format": .function, #""""abc""""#: .string, "}}}": .operator, "\r\n\"\"\"\"": .string
        ])
    ])
    func interpolatedLiterals(_ example: HighlightingCase) throws {
        let expectations = example.expectations.merging(["return": .keyword, "true": .boolean]) { first, _ in first }
        try HighlightingCase("var text = \(example.source); return true;", expectations).check(.cSharp)
    }

    @Test("Unfinished strings keep the intended extent", arguments: [
        HighlightingCase("$\"unfinished\r\nreturn false;", ["$\"unfinished": .string, "false": .boolean]),
        HighlightingCase("var bytes = \"\"\"\"open\r\n\"\"\" still open", ["\"\"\"\"open\r\n\"\"\" still open": .string]),
        HighlightingCase(#"var json = $$"""{{Get("key")"#, [#"$$""""#: .string, "{{": .operator, "Get": .function, #""key""#: .string]),
        HighlightingCase(#"var text = "hello"u8more;"#, [#""hello""#: .string, "u8more": .identifier])
    ])
    func incompleteLiterals(_ example: HighlightingCase) throws {
        try example.check(.cSharp)
    }

    @Test("Identifiers, declarations, attributes and calls", arguments: [
        HighlightingCase("int @class = @namespace.@event;", ["@class": .identifier, "@namespace": .identifier, "@event": .property]),
        HighlightingCase("class @enum { void @return() => @保存(); }", ["@enum": .className, "@return": .function, "@保存": .function]),
        HighlightingCase("file sealed record person(string Name);", ["file": .keyword, "record": .keyword, "person": .className]),
        HighlightingCase("record /* note */ person(int Id);", ["record": .keyword, "person": .className, "/* note */": .comment]),
        HighlightingCase("public delegate void Notify(string message);", ["delegate": .keyword, "Notify": .className, "message": .identifier]),
        HighlightingCase("global using static global::System.Math;", ["global": .keyword, "::": .operator, "Math": .className]),
        HighlightingCase("using System.Collections.Generic; var t = new System.Threading.CancellationToken();", ["Generic": .className, "CancellationToken": .className]),
        HighlightingCase("Token x = new(value); var title = new Book().Title;", ["value": .identifier, "Book": .className, "Title": .property]),
        HighlightingCase("var names = new[] { MakeName(), ReadName() };", ["MakeName": .function, "ReadName": .function]),
        HighlightingCase("var record = new Widget(); return record;", ["record": .identifier, "Widget": .className]),
        HighlightingCase("T Convert<T>(object input) where T : notnull => (T)input;", ["Convert": .function, "input": .identifier, "where": .keyword, "notnull": .keyword]),
        HighlightingCase("var item = list.OfType<Dictionary<string, int>>().FirstOrDefault()?.Count;", ["OfType": .function, "Dictionary": .className, "FirstOrDefault": .function, "Count": .property]),
        HighlightingCase("var values = new List<int>(); var test = a < b && c > (d);", ["List": .className, "a": .identifier, "&&": .operator]),
        HighlightingCase(#"[Obsolete("Use Save")] public void Write() {}"#, ["Obsolete": .attribute, "Write": .function]),
        HighlightingCase(#"[System.Obsolete("legacy"), Serializable] class Old {}"#, ["Obsolete": .attribute, "Serializable": .attribute, "Old": .className]),
        HighlightingCase(#"record Model([property: JsonPropertyName("id")] int Id);"#, ["JsonPropertyName": .attribute, "Model": .className]),
        HighlightingCase("var n = data[Find(key)] + data[Index];", ["Find": .function, "Index": .className]),
        HighlightingCase("var name = nameof(person.Address.City);", ["nameof": .keyword, "Address": .property, "City": .property])
    ])
    func identifiers(_ example: HighlightingCase) throws {
        try example.check(.cSharp)
    }

    @Test("Patterns, constraints, queries and contextual keywords", arguments: [
        HighlightingCase("var copy = person with { Name = other.Title };", ["with": .keyword, "Name": .property, "Title": .property]),
        HighlightingCase("case int n when n is not 0 and (< 10 or > 20):", ["when": .keyword, "not": .keyword, "and": .keyword, "or": .keyword]),
        HighlightingCase("static int Size<T>() where T : unmanaged => sizeof(T);", ["Size": .function, "where": .keyword, "unmanaged": .keyword]),
        HighlightingCase("from n in values where n > 0 orderby n descending select n", ["from": .keyword, "where": .keyword, "orderby": .keyword, "descending": .keyword, "select": .keyword]),
        HighlightingCase("from p in people join t in teams on p.Id equals t.OwnerId group p by t into g select g.Key", ["join": .keyword, "on": .keyword, "equals": .keyword, "group": .keyword, "by": .keyword, "into": .keyword, "Key": .property]),
        HighlightingCase("var from = item.select; var file = stream.get();", ["from": .identifier, "select": .property, "file": .identifier, "get": .function]),
        HighlightingCase("var next = from + 1; return get;", ["from": .identifier, "get": .identifier]),
        HighlightingCase("public string Name { get => field; set => field = value; }", ["Name": .property, "field": .keyword, "value": .keyword]),
        HighlightingCase("var field = Read(); return value;", ["field": .identifier, "value": .identifier]),
        HighlightingCase("public required string Name { get; init; }", ["required": .keyword, "get": .keyword, "init": .keyword]),
        HighlightingCase("extension(string text) { public bool Empty => text.Length == 0; }", ["extension": .keyword, "Length": .property])
    ])
    func keywords(_ example: HighlightingCase) throws {
        try example.check(.cSharp)
    }

    @Test("Directives, numbers and C# operators", arguments: [
        HighlightingCase("  # nullable enable\r\n#if DEBUG\r\n#endif", ["# nullable": .directive, "#if": .directive, "#endif": .directive]),
        HighlightingCase("var part = data?[1..^1] ?? fallback;", ["?[": .operator, "..": .operator, "^": .operator, "??": .operator]),
        HighlightingCase("string?[] labels = [];", ["?": .operator]),
        HighlightingCase("unsafe { int** ptr = &value; }", ["unsafe": .keyword, "*": .operator]),
        HighlightingCase("flags >>>= 2; items ??= [..other];", [">>>=": .operator, "??=": .operator, "..": .operator]),
        HighlightingCase("var a = 0x_FFUL + 0b_1001u; var b = .5e+2m;", ["0x_FFUL": .number, "0b_1001u": .number, ".5e+2m": .number]),
        HighlightingCase("var hex = 0xFF.Equals(255);", ["0xFF": .number, ".": .operator, "Equals": .function])
    ])
    func operators(_ example: HighlightingCase) throws {
        try example.check(.cSharp)
    }
}
