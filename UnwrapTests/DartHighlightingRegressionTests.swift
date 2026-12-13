//
//  DartHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Dart syntax highlighting")
struct DartHighlightingRegressionTests {
    @Test("Generic calls cannot cross an unmatched closing delimiter", arguments: [
        HighlightingCase("if (a < b) { print(c > (d)); }", ["a": .identifier]),
        HighlightingCase("check(a < b) && c > (d)", ["a": .identifier]),
        HighlightingCase("if (flags[a < b] == (c > (d))) {}", ["a": .identifier]),
        HighlightingCase("if (flags[a < b] > (d)) {}", ["a": .identifier]),
        HighlightingCase("convert<Map<String, List<int>>>(value)", ["convert": .function]),
        HighlightingCase("read<void Function({int amount})>(item)", ["read": .function]),
        HighlightingCase("build<(int, {String name})>(value)", ["build": .function])
    ])
    func genericCallDelimiters(_ sample: HighlightingCase) throws {
        try sample.check(.dart)
    }

    @Test("Strings include interpolations, nested literals and escapes", arguments: [
        (#"'Hi, ${user['name'] ?? 'guest'}!'"#, ["'Hi, ", "'name'", "'guest'", "!'"]),
        (#""${items.map((x) => "[${x["id"]}]").join(", ")}""#, ["\"", "\"[", "\"id\"", "]\"", "\", \"", "\""]),
        (#"'${format({'key': '}'}, /* } ' /* nested */ */ 'value')}'"#, ["'", "'key'", "'}'", "'value'", "'"]),
        (#"'${r'\'} and ${r'${raw}'}'"#, ["'", #"r'\'"#, " and ", "r'${raw}'", "'"]),
        ("'${lookup(// } ' comment\r\n  'café')}'", ["'", "'café'", "'"]),
        (#"'${'it\'s'} \$name \\ ${'ok'}'"#, ["'", #"'it\'s'"#, #" \$name \\ "#, "'ok'", "'"]),
        ("'''first\r\n${'''inner''' + 'end'}\r\nlast'''", ["'''first\r\n", "'''inner'''", "'end'", "\r\nlast'''"])
    ])
    func strings(literal: String, segments: [String]) throws {
        let source = "final label = \(literal); return label;"
        let code = try HighlightingCase(source, [:]).highlighted(.dart)
        #expect(code.tokens.filter { $0.kind == .string }.map { String(source[$0.range]) } == segments)
        #expect(code.tokens.suffix(2).map(\.kind) == [.keyword, .identifier])
        #expect(code.tokens.suffix(2).map { source[$0.range] } == ["return", "label"])
    }

    @Test("Raw strings stay intact and leave subsequent code visible", arguments: [
        #"r"""${price} "quoted" \path\to\file""""#,
        #"r'''${'text'} \'''"#,
        #"r'${value}\'"#
    ])
    func rawStrings(_ literal: String) throws {
        try HighlightingCase("final label = \(literal); return label;", [
            literal: .string, "return": .keyword, "label": .identifier
        ]).check(.dart)
    }

    @Test("Comments and unfinished literals end at the correct boundary", arguments: [
        HighlightingCase("#!/usr/bin/env dart\r\nvoid main() {}", ["#!/usr/bin/env dart": .comment, "main": .function]),
        HighlightingCase("#! /* script\nlabel: while (true) {}", [
            "#! /* script": .comment, "label": .identifier, "while": .keyword
        ]),
        HighlightingCase("/* a /* b */ c */ var x;", ["/* a /* b */ c */": .comment, "var": .keyword]),
        HighlightingCase("/** [Widget] /* note */ end */ class App {}", [
            "/** [Widget] /* note */ end */": .documentationComment, "App": .className
        ]),
        HighlightingCase("/// [App]\r\n//! note\r\n/*! text */", [
            "/// [App]": .documentationComment, "//! note": .comment, "/*! text */": .comment
        ]),
        HighlightingCase("/* start /* nested */ unfinished", ["/* start /* nested */ unfinished": .comment]),
        HighlightingCase("'oops\\\r\nfinal value = true;", ["'oops\\": .string, "final": .keyword, "true": .boolean]),
        HighlightingCase("'${map['key']", ["'": .string, "${": .operator, "map": .identifier, "'key'": .string]),
        HighlightingCase("final s = '''one\ntwo", ["'''one\ntwo": .string])
    ])
    func boundaries(_ example: HighlightingCase) throws {
        try example.check(.dart)
    }

    @Test("Dart operators, records and numeric literals", arguments: [
        HighlightingCase("count ~/= 2; return count ~/ 3;", ["~/=": .operator, "~/": .operator]),
        HighlightingCase("builder?..write(text)..close();", ["?..": .operator, "..": .operator, "write": .function]),
        HighlightingCase("final items = [...?extras, ...defaults];", ["...?": .operator, "...": .operator]),
        HighlightingCase("final id = entry?.$1 ?? pair.$2;", ["$1": .property, "$2": .property, "??": .operator]),
        HighlightingCase("var scale = .25e-3; var color = 0xFF__00.abs();", [
            ".25e-3": .number, "0xFF__00": .number, "abs": .function
        ]),
        HighlightingCase("final count = 100__000_000__000_000.toString();", [
            "100__000_000__000_000": .number, ".": .operator, "toString": .function
        ]),
        HighlightingCase("if (value is! String) return null;", ["is": .keyword, "!": .operator, "String": .className]),
        HighlightingCase("String operator [](int i) => values[i];", ["operator": .keyword, "[]": .operator]),
        HighlightingCase("void operator []=(int i, int n) => values[i] = n;", ["[]=": .operator, "=": .operator]),
        HighlightingCase("final names = [#widget, #model.name, #[]=];", [
            "#widget": .string, "#model.name": .string, "#[]=": .string
        ])
    ])
    func expressions(_ example: HighlightingCase) throws {
        try example.check(.dart)
    }

    @Test("Flutter constructors, named arguments and member names", arguments: [
        HighlightingCase("const App({super.key});", ["App": .className, "super": .keyword, "key": .property]),
        HighlightingCase("@override Widget build(BuildContext context) => const Text('Hi');", [
            "@override": .attribute, "build": .function, "BuildContext": .className, "Text": .className
        ]),
        HighlightingCase("return Scaffold(body: Text(title, style: Theme.of(context).textTheme.bodyLarge));", [
            "Scaffold": .className, "body": .property, "style": .property, "of": .function, "bodyLarge": .property
        ]),
        HighlightingCase("final info = (name: ready ? first : second, age: 42);", [
            "name": .property, "first": .identifier, "second": .identifier, "age": .property
        ]),
        HighlightingCase("State<Panel> createState() => _PanelState();", [
            "createState": .function, "_PanelState": .className
        ]),
        HighlightingCase("factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);", [
            "factory": .keyword, "fromJson": .function, "_$UserFromJson": .function
        ]),
        HighlightingCase("final base = service.get(url); store?.set(base);", [
            "base": .identifier, "get": .function, "set": .function
        ]),
        HighlightingCase("Text('Title', // appearance\r\n style: heading)", ["style": .property, "heading": .identifier]),
        HighlightingCase("items..hide()..show(); return state?.when;", [
            "hide": .function, "show": .function, "when": .property
        ]),
        HighlightingCase("String get name => _name; set title(String value) {}", [
            "get": .keyword, "name": .property, "set": .keyword, "title": .property
        ]),
        HighlightingCase("part of library_name; import 'api.dart' show Item;", [
            "part": .keyword, "of": .keyword, "show": .keyword
        ])
    ])
    func flutter(_ example: HighlightingCase) throws {
        try example.check(.dart)
    }

    @Test("Declarations, generic calls and comparisons", arguments: [
        HighlightingCase("extension type UserId(int value) {}", ["type": .keyword, "UserId": .className]),
        HighlightingCase("final type = response.type;", ["type": .identifier, "response": .identifier]),
        HighlightingCase("typedef callback = void Function(int);", ["callback": .className, "Function": .className]),
        HighlightingCase("final model = context.watch<Map<String, User?>>();", [
            "watch": .function, "Map": .className, "User": .className
        ]),
        HighlightingCase("final page = read</* < */ Page> /* cache */ ();", [
            "read": .function, "/* < */": .comment, "/* cache */": .comment
        ]),
        HighlightingCase("T parse<T extends Object>(String text) => read<T>(text);", [
            "parse": .function, "extends": .keyword, "read": .function
        ]),
        HighlightingCase("final pair = await fetch<(int, String)?>();", ["await": .keyword, "fetch": .function]),
        HighlightingCase("if (value case [int a, int b] when (a < b)) print(a);", [
            "case": .keyword, "when": .keyword, "a": .identifier
        ]),
        HighlightingCase("extension Pretty on int {}", ["on": .keyword, "int": .builtin]),
        HighlightingCase("try { run(); } on FormatException catch (e) {}", ["on": .keyword, "catch": .keyword]),
        HighlightingCase("switch (x) { case int n when n > 0: break; }", ["when": .keyword, "break": .keyword]),
        HighlightingCase("final y = switch (x) { int n when !n.isEven => n, _ => 0 };", ["when": .keyword]),
        HighlightingCase("sealed class Result {} base mixin HasKey {}", ["sealed": .keyword, "base": .keyword]),
        HighlightingCase("final ok = a < b && c > (d);", ["a": .identifier, "&&": .operator, "c": .identifier]),
        HighlightingCase("final item = context.read<Map<String, int>", ["read": .property, "int": .builtin])
    ])
    func types(_ example: HighlightingCase) throws {
        try example.check(.dart)
    }

    @Test("Contextual words can also be variable names")
    func contextualNames() throws {
        let source = "final set = {1, 2}; final part = set.first; print(part);"
        let code = try HighlightingCase(source, [:]).highlighted(.dart)
        for word in ["set", "part"] {
            #expect(code.tokens.filter { source[$0.range] == word }.map(\.kind) == [.identifier, .identifier])
        }
    }

    @Test("Contextual names retain their roles at declaration and use", arguments: [
        ("final on = true; if (on) print('lit');", "on", SyntaxTokenKind.identifier),
        ("final when = DateTime.now(); print(when);", "when", .identifier),
        ("void on(String event) => print(event); on('ready');", "on", .function),
        ("void listen(Stream<int> s, void Function(int) on) { s.listen(on); }", "on", .identifier),
        ("final on = data['on'] ?? false; final off = !on;", "on", .identifier)
    ])
    func contextualUses(source: String, name: String, kind: SyntaxTokenKind) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.dart)
        #expect(code.tokens.filter { source[$0.range] == name }.map(\.kind) == [kind, kind])
    }
}
