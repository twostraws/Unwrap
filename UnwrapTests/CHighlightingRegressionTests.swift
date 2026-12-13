//
//  CHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@MainActor
@Suite("C highlighting")
struct CHighlightingRegressionTests {
    @Test("A full stop in a comment cannot turn the next name into a member", arguments: [
        "// Reset the total.\ntotal = 0;",
        "void reset(void) { // Reset the total.  \r\n    total = 0; }",
        "int total = 1; /// Clear it.\ntotal = 0;",
        "int sum = 1; // continuation \\\nends here.\ntotal += sum;"
    ])
    func sentenceEnd(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.c)
        let names = code.tokens.filter { source[$0.range] == "total" }
        #expect(names.last?.kind == .identifier)
        #expect(names.last?.scopes == ["source.c", "identifier"])
    }

    @Test("A genuine member operator survives an intervening comment", arguments: [
        "state. // current count.\n total = 0;",
        "state. /* current count */ total = 0;",
        "state-> // current count.\n total = 0;"
    ])
    func memberAfterComment(_ source: String) throws {
        try HighlightingCase(source, ["total": .property]).check(.c)
    }

    @Test("Preprocessing directives, header names and macro operators", arguments: [
        HighlightingCase("#include <stdio.h> // libc", ["#include": .directive, "<stdio.h>": .string, "// libc": .comment]),
        HighlightingCase("  # include /* local */ <sys/types.h>", [
            "# include": .directive, "/* local */": .comment, "<sys/types.h>": .string
        ]),
        HighlightingCase("/* config */ #\tinclude \"café.h\"", ["#\tinclude": .directive, "\"café.h\"": .string]),
        HighlightingCase("#include \\\r\n <stddef.h>", ["<stddef.h>": .string]),
        HighlightingCase("# \\\n include <math.h>", ["# \\\n include": .directive, "<math.h>": .string]),
        HighlightingCase("#include /* platform\n   types */ <stdint.h>", [
            "/* platform\n   types */": .comment, "<stdint.h>": .string
        ]),
        HighlightingCase("#if __has_include(<lib/name.h>)", ["__has_include": .builtin, "<lib/name.h>": .string]),
        HighlightingCase("#embed <assets/data.bin> limit(32)", ["<assets/data.bin>": .string, "32": .number]),
        HighlightingCase("#include <unfinished\r\nint x;", ["<unfinished": .string, "int": .keyword]),
        HighlightingCase("#include\n< y && z > 0", ["<": .operator, ">": .operator, "y": .identifier]),
        HighlightingCase("#define JOIN(a, b) a##b", ["#define": .directive, "JOIN": .function, "##": .operator]),
        HighlightingCase("#define QUOTE(value) #value", ["#": .operator, "QUOTE": .function]),
        HighlightingCase("#define QUOTE(x) \\\n  #x\n#undef QUOTE", ["#": .operator, "#undef": .directive]),
        HighlightingCase("#define MASK (1u << 3)", ["MASK": .identifier, "1u": .number, "<<": .operator]),
        HighlightingCase("#if !defined(CONFIG) && defined DEBUG", ["defined": .keyword, "DEBUG": .identifier]),
        HighlightingCase("#elif ENABLED && \\\r\n defined(EXTRA)\r\nint f();", ["defined": .keyword, "f": .function]),
        HighlightingCase("int defined(int value);", ["defined": .function]),
        HighlightingCase("#define LOG(...) fprintf(stderr, __VA_ARGS__)", [
            "...": .operator, "fprintf": .function, "stderr": .builtin, "__VA_ARGS__": .builtin
        ])
    ])
    func preprocessing(_ sample: HighlightingCase) throws {
        try sample.check(.c)
    }

    @Test("Encoding prefixes, escaped quotes and line splicing", arguments: [
        HighlightingCase(#"const char8_t *s = u8"café";"#, ["char8_t": .builtin, #"u8"café""#: .string]),
        HighlightingCase(#"L"say \"hi\"" L"!""#, [#"L"say \"hi\"""#: .string, #"L"!""#: .string]),
        HighlightingCase(#"u"/* text */" U"水""#, [#"u"/* text */""#: .string, #"U"水""#: .string]),
        HighlightingCase(#"L'\n', U'β', u'\'', u8'x'"#, [
            #"L'\n'"#: .string, "U'β'": .string, #"u'\''"#: .string, "u8'x'": .string
        ]),
        HighlightingCase(#"r"value" suffixL"more""#, [
            "r": .identifier, #""value""#: .string, "suffixL": .identifier, #""more""#: .string
        ]),
        HighlightingCase("u8\"a\\\r\nb\";", ["u8\"a\\\r\nb\"": .string]),
        HighlightingCase("L\"partial\r\nreturn 1;", ["L\"partial": .string, "return": .keyword]),
        HighlightingCase("// ignore \\\r\nreturn 0;\r\nint value;", ["// ignore \\\r\nreturn 0;": .comment, "int": .keyword]),
        HighlightingCase("/// notes \\\ncontinued\nvoid f();", ["/// notes \\\ncontinued": .documentationComment, "f": .function])
    ])
    func literalsAndComments(_ sample: HighlightingCase) throws {
        try sample.check(.c)
    }

    @Test("C declarations, types and member expressions", arguments: [
        HighlightingCase("constexpr bool ready = true;", ["constexpr": .keyword, "bool": .keyword, "true": .boolean]),
        HighlightingCase("thread_local void *p = nullptr;", ["thread_local": .keyword, "nullptr": .keyword]),
        HighlightingCase("alignas(16) _BitInt(8) bits;", ["alignas": .keyword, "_BitInt": .keyword]),
        HighlightingCase("static_assert(alignof(long) > 0);", ["static_assert": .keyword, "alignof": .keyword]),
        HighlightingCase("typeof_unqual(x) y = (typeof(x))0;", ["typeof_unqual": .keyword, "typeof": .keyword]),
        HighlightingCase("uint32_t length = (uint32_t)(uintptr_t)ptr;", ["uint32_t": .builtin, "uintptr_t": .builtin]),
        HighlightingCase("union storage *s; enum mode m;", ["storage": .className, "mode": .className]),
        HighlightingCase("p->next->value = obj.field;", ["next": .property, "value": .property, "field": .property]),
        HighlightingCase("p->callback(p->context);", ["callback": .function, "context": .property]),
        HighlightingCase("p-> /* dispatch */ run /* now */ (p);", ["run": .function, "/* now */": .comment]),
        HighlightingCase("int read // signature\r\n(void);", ["read": .function, "// signature": .comment]),
        HighlightingCase("struct point p = { .x = 2 };", ["point": .className, "x": .property]),
        HighlightingCase("[[nodiscard]] int compute(void);", ["nodiscard": .attribute, "compute": .function]),
        HighlightingCase("[[maybe_unused, gnu::aligned(sizeof(int))]] int v;", [
            "maybe_unused": .attribute, "gnu": .attribute, "aligned": .attribute, "sizeof": .keyword, "v": .identifier
        ]),
        HighlightingCase("[[partial;\nvoid recover();", ["partial": .attribute, "void": .keyword, "recover": .function]),
        HighlightingCase("int nodiscard(int value);", ["nodiscard": .function])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.c)
    }

    @Test("Typedefs style both the alias declaration and uses in the same scope", arguments: [
        ("typedef struct { int x; } Point; Point origin;", "Point"),
        ("typedef unsigned long Index; Index count;", "Index"),
        ("typedef void (*Callback)(int status); Callback notify;", "Callback"),
        ("typedef void (*handler)(const char *message); handler log;", "handler"),
        ("typedef int Status /* code */; Status value;", "Status")
    ])
    func aliases(_ source: String, name: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.c)
        let names = result.tokens.filter { $0.kind == .className }.map { source[$0.range] }
        #expect(names == [Substring(name), Substring(name)])
    }

    @Test("A comma can introduce a second typedef in the same declaration")
    func multipleAliases() throws {
        let source = "typedef int index, *position; index n; position p;"
        let result = try HighlightingCase(source, [:]).highlighted(.c)
        let names = result.tokens.filter { $0.kind == .className }.map { source[$0.range] }
        #expect(names == ["index", "position", "index", "position"])
    }

    @Test("Local aliases leave scope at the closing brace")
    func localAlias() throws {
        let source = "void f(void) { typedef int item; item n; } int item;"
        let result = try HighlightingCase(source, [:]).highlighted(.c)
        #expect(result.tokens.filter { source[$0.range] == "item" }.map(\.kind) == [.className, .className, .identifier])
    }

    @Test("Consecutive pointer stars are separate operators")
    func pointerStars() throws {
        let result = try HighlightingCase("char **argv;", [:]).highlighted(.c)
        let operators = result.tokens.filter { $0.kind == .operator }
        #expect(operators.map { result.source[$0.range] } == ["*", "*"])
    }

    @Test("C23 separators and floating-point exponents", arguments: [
        HighlightingCase("10'000'000ULL + 0b1010'0011u", ["10'000'000ULL": .number, "0b1010'0011u": .number]),
        HighlightingCase("double f = 0x1.p+2f + 1.e-3;", ["0x1.p+2f": .number, "1.e-3": .number]),
        HighlightingCase("unsigned _BitInt(8) a = 42uwb;", ["42uwb": .number]),
        HighlightingCase("_Decimal32 d = 1.2df;", ["_Decimal32": .keyword, "1.2df": .number])
    ])
    func numbers(_ sample: HighlightingCase) throws {
        try sample.check(.c)
    }
}
