//
//  JavaHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Java syntax highlighting")
struct JavaHighlightingRegressionTests {
    @Test("Declarations and contextual keywords", arguments: [
        HighlightingCase("public non-sealed class Child extends Parent {}", ["non-sealed": .keyword, "Child": .className]),
        HighlightingCase("sealed abstract class Node permits Leaf, Branch {}", ["sealed": .keyword, "permits": .keyword, "Leaf": .className]),
        HighlightingCase("non-sealed /* note */ interface item {}", ["non-sealed": .keyword, "/* note */": .comment, "item": .className]),
        HighlightingCase("int delta = non-sealed + non-sealedCount;", ["non": .identifier, "-": .operator, "sealed": .identifier, "sealedCount": .identifier]),
        HighlightingCase("record /* id */ pair<T>(T first, T second) {}", ["record": .keyword, "pair": .className, "first": .identifier]),
        HighlightingCase("final var /* local */ café = record.value();", ["var": .keyword, "café": .identifier, "record": .identifier, "value": .function]),
        HighlightingCase("for (var name : names) log(name);", ["var": .keyword, "name": .identifier, "log": .function]),
        HighlightingCase("items.forEach((var _) -> tick());", ["var": .keyword, "_": .keyword, "->": .operator, "tick": .function]),
        HighlightingCase("case Point(var x, var y) when x > y -> { yield x; }", ["Point": .className, "var": .keyword, "when": .keyword, "yield": .keyword]),
        HighlightingCase("if (obj instanceof Box(Point(int x, int y))) return x;", ["Box": .className, "Point": .className, "int": .builtin]),
        HighlightingCase("case String s when !s.isBlank() -> s;", ["String": .className, "when": .keyword, "isBlank": .function]),
        HighlightingCase("case 1 -> { // reason\r\n yield /* value */ compute /* hint */ (x); }", ["yield": .keyword, "compute": .function]),
        HighlightingCase("case 2 -> { yield .5F; }", ["yield": .keyword, ".5F": .number]),
        HighlightingCase("case 3 -> { yield x==y; }", ["yield": .keyword, "==": .operator]),
        HighlightingCase("case Box(var when) -> 0;", ["when": .identifier, "Box": .className]),
        HighlightingCase("int record = 1, yield = 2, when = 3, var = 4;", ["record": .identifier, "yield": .identifier, "when": .identifier, "var": .identifier]),
        HighlightingCase("yield++;", ["yield": .identifier, "++": .operator]),
        HighlightingCase("yield += n;", ["yield": .identifier, "+=": .operator]),
        HighlightingCase("void open() { this.record(); Thread.yield(); api.when(x); }", ["open": .function, "record": .function, "yield": .function, "when": .function]),
        HighlightingCase("return info.module + event.sealed + data.permits;", ["module": .property, "sealed": .property, "permits": .property])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.java)
    }

    @Test("Modules and annotations", arguments: [
        HighlightingCase("open module example.api { requires transitive java.sql; }", ["open": .keyword, "module": .keyword, "requires": .keyword, "transitive": .keyword]),
        HighlightingCase("module app { exports p to q; opens p.impl to tests; }", ["exports": .keyword, "to": .keyword, "opens": .keyword]),
        HighlightingCase("module m { uses a.Service; provides a.Service with b.Impl; }", ["uses": .keyword, "provides": .keyword, "with": .keyword]),
        HighlightingCase("import module java.base;", ["import": .keyword, "module": .keyword]),
        HighlightingCase("void send(String to, int with) { requires(to); uses(with); }", ["to": .identifier, "with": .identifier, "requires": .function, "uses": .function]),
        HighlightingCase("@java.lang.Override public String toString() {}", ["@java.lang.Override": .attribute, "toString": .function]),
        HighlightingCase("@example.$Rule(value = \"on\") public @interface flag {}", ["@example.$Rule": .attribute, "\"on\"": .string, "@interface": .keyword, "flag": .className]),
        HighlightingCase("@Retention(RetentionPolicy.RUNTIME) @interface Flag {}", ["@Retention": .attribute, "RUNTIME": .property, "Flag": .className]),
        HighlightingCase("String $name = 用户$2; var _tag = $$;", ["$name": .identifier, "用户$2": .identifier, "_tag": .identifier, "$$": .identifier])
    ])
    func modulesAndAnnotations(_ sample: HighlightingCase) throws {
        try sample.check(.java)
    }

    @Test("Type arguments, constructors and method references", arguments: [
        HighlightingCase("throw new IllegalArgumentException(message);", ["new": .keyword, "IllegalArgumentException": .className, "message": .identifier]),
        HighlightingCase("var file = new java.io.File(path);", ["File": .className, "path": .identifier]),
        HighlightingCase("stream.map(String::trim).forEach(System.out::println);", ["::": .operator, "trim": .function, "out": .property, "println": .function]),
        HighlightingCase("list.stream().map(Thing::new).toList();", ["Thing": .className, "new": .keyword, "toList": .function]),
        HighlightingCase("Supplier<List<String>> s = Collections::<String>emptyList;", ["Collections": .className, "String": .className, "emptyList": .function]),
        HighlightingCase("var fn = Processor::<String[]>transform;", ["String": .className, "transform": .function]),
        HighlightingCase("String::;\r\nint count = 0;", ["::": .operator, "int": .builtin, "count": .identifier]),
        HighlightingCase("return Collections.<Map<String, ?>>emptyList();", ["Map": .className, "?": .operator, "emptyList": .function]),
        HighlightingCase("var n = Environment /* setup */ .open /* path */ (dir);", ["open": .function, "dir": .identifier]),
        HighlightingCase("if (A < B && C < D) bits >>>= 2;", ["&&": .operator, ">>>=": .operator]),
        HighlightingCase("boolean ready = ok?.5f > min:false;", ["?": .operator, ".5f": .number, "false": .boolean]),
        HighlightingCase("if (a < b >> 1) n >>>= 2; return mask >>> bits;", [">>": .operator, ">>>=": .operator, ">>>": .operator])
    ])
    func types(_ sample: HighlightingCase) throws {
        try sample.check(.java)
    }

    @Test("Each generic type argument list closes independently of shift operators", arguments: [
        "Map<String, List<Set<? extends Number>>> values;",
        "public static <T extends Iterable<List<String[]>>> void run(T input) {}"
    ])
    func nestedTypeArguments(_ source: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.java)
        let closingBrackets = result.tokens.filter { $0.kind == .operator && source[$0.range].first == ">" }
        #expect(closingBrackets.map { source[$0.range] } == [">", ">", ">"])
    }

    @Test("Numeric literals, text blocks and recovery after malformed input", arguments: [
        HighlightingCase("double value = 0x1.fp-3 + 0x.8p+2D + 3.e-2;", ["0x1.fp-3": .number, "0x.8p+2D": .number, "3.e-2": .number]),
        HighlightingCase("long mask = 0b1010_1100L | 0xCA__FEL | 123__456L;", ["0b1010_1100L": .number, "0xCA__FEL": .number, "123__456L": .number]),
        HighlightingCase(#"char quote = '\''; String s = "\"quoted\"";"#, [#"'\''"#: .string, #""\"quoted\"""#: .string]),
        HighlightingCase("var s = \"\"\" \r\n// text \\\"\"\" here\r\n\"\"\".strip();", ["\"\"\" \r\n// text \\\"\"\" here\r\n\"\"\"": .string, "strip": .function]),
        HighlightingCase("String text = \"\"\"\nunfinished\n// text", ["\"\"\"\nunfinished\n// text": .string]),
        HighlightingCase("var broken = \"oops\\\r\nreturn false;", ["\"oops\\": .string, "return": .keyword, "false": .boolean]),
        HighlightingCase("String s = \"\"\"oops\r\nint count = 2;", ["int": .builtin, "count": .identifier, "2": .number]),
        HighlightingCase("/// Docs\r\n//! note\r\n/*! keep */ int n;", ["/// Docs": .documentationComment, "//! note": .comment, "/*! keep */": .comment, "n": .identifier])
    ])
    func literals(_ sample: HighlightingCase) throws {
        try sample.check(.java)
    }
}
