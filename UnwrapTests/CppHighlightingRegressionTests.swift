//
//  CppHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@MainActor
@Suite("C++ syntax highlighting")
struct CppHighlightingRegressionTests {
    @Test("Encoded literals, raw strings and literal suffixes retain their boundaries", arguments: [
        HighlightingCase(#"auto text = u8"naïve \"quote\""sv;"#, [#"u8"naïve \"quote\""sv"#: .string]),
        HighlightingCase(#"auto msg = L"wide"s; auto c = L'\'';"#, [#"L"wide"s"#: .string, #"L'\''"#: .string]),
        HighlightingCase("auto letter = u'β'; auto sign = U'∫';", ["u'β'": .string, "U'∫'": .string]),
        HighlightingCase("auto bytes = u8'x'; auto n = 'a'_key;", ["u8'x'": .string, "'a'_key": .string]),
        HighlightingCase(#"int operator""_tag(unsigned long long x);"#, ["operator": .keyword, #""""#: .string, "_tag": .function]),
        HighlightingCase(#"auto data = R"json({"x": ")"})json"_json;"#, [#"R"json({"x": ")"})json"_json"#: .string]),
        HighlightingCase("u8R\"x(//\r\n)xy\" /*)x\"sv; int n;", ["u8R\"x(//\r\n)xy\" /*)x\"sv": .string, "int": .keyword]),
        HighlightingCase(#"auto s = u"one" u"two";"#, [#"u"one""#: .string, #"u"two""#: .string, "s": .identifier]),
        HighlightingCase("auto x = U\"partial\r\nreturn false;", ["U\"partial": .string, "return": .keyword, "false": .boolean]),
        HighlightingCase("LR\"tag(partial\r\n// still raw", ["LR\"tag(partial\r\n// still raw": .string]),
        HighlightingCase("auto n = 1'000'000uz; auto bits = 0b1010'0001u;", ["1'000'000uz": .number, "0b1010'0001u": .number]),
        HighlightingCase("auto mask = 0xDEAD'BEEFULL; auto c = 'z';", ["0xDEAD'BEEFULL": .number, "'z'": .string]),
        HighlightingCase("auto d = 12.5_km; auto t = 250ms; auto x = 7_µs;", ["12.5_km": .number, "250ms": .number, "7_µs": .number])
    ])
    func literals(_ sample: HighlightingCase) throws {
        try sample.check(.cpp)
    }

    @Test("Directives, module declarations and header units", arguments: [
        HighlightingCase("  # include <bits/stdc++.h>\r\nint main() {}", ["# include": .directive, "<bits/stdc++.h>": .string, "main": .function]),
        HighlightingCase("#define LABEL(x) #x\r\n#define JOIN(a,b) a ## b", ["#define": .directive, "#": .operator, "##": .operator]),
        HighlightingCase("#if __cplusplus >= 202002L\r\nstd::uint64_t value;\r\n#endif", ["__cplusplus": .builtin, "202002L": .number, "uint64_t": .builtin]),
        HighlightingCase("#if defined(DEBUG)\n#define FLAG (1)\n#endif", ["defined": .keyword, "FLAG": .identifier, "1": .number]),
        HighlightingCase("// next line \\\r\nstill comment\r\nbool ok = true;", ["// next line \\\r\nstill comment": .comment, "true": .boolean]),
        HighlightingCase("export module text; import <string_view>;", ["module": .keyword, "import": .keyword, "<string_view>": .string]),
        HighlightingCase("module;\nexport import :detail;", ["module": .keyword, "import": .keyword, "detail": .identifier]),
        HighlightingCase("int module = 3; void import() {}", ["module": .identifier, "import": .function])
    ])
    func directives(_ sample: HighlightingCase) throws {
        try sample.check(.cpp)
    }

    @Test("C++ declarations and contextual specifiers", arguments: [
        HighlightingCase("int restrict = 0; bool ok = false;", ["restrict": .identifier, "false": .boolean]),
        HighlightingCase("union value { int n; }; using count = unsigned;", ["value": .className, "count": .className]),
        HighlightingCase("template<typename item> concept printable = requires(item t) {};", ["item": .className, "printable": .className, "requires": .keyword]),
        HighlightingCase("struct widget final : Base { void draw() const noexcept override; };", ["widget": .className, "final": .keyword, "override": .keyword]),
        HighlightingCase("void run() override final {}", ["override": .keyword, "final": .keyword]),
        HighlightingCase("auto final = 0; int override = 2; auto result = final;", ["final": .identifier, "override": .identifier]),
        HighlightingCase("bool ok = valid && final; int bit = mask & override;", ["final": .identifier, "override": .identifier]),
        HighlightingCase("struct [[nodiscard]] result final {};", ["result": .className, "final": .keyword, "nodiscard": .attribute]),
        HighlightingCase(#"[[nodiscard("check")]] constexpr bool ready();"#, ["nodiscard": .attribute, #""check""#: .string, "ready": .function]),
        HighlightingCase("[[maybe_unused, gnu::always_inline]] int read();", ["maybe_unused": .attribute, "gnu": .attribute, "always_inline": .attribute]),
        HighlightingCase("[[assume(valid(x) && y > 0)]];", ["assume": .attribute, "valid": .function, "x": .identifier, "y": .identifier]),
        HighlightingCase("[[partial;\r\nint run();", ["partial": .attribute, "int": .keyword, "run": .function]),
        HighlightingCase("int likely = values[index]; return unlikely(n);", ["likely": .identifier, "index": .identifier, "unlikely": .function])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.cpp)
    }

    @Test("Type aliases are visible to later declarations in their scope")
    func aliases() throws {
        let sample = HighlightingCase(
            "void f() { using index = unsigned; index i; typedef std::pair<key, value> entry; entry e; } int index;",
            ["key": .identifier, "value": .identifier]
        )
        try sample.check(.cpp)
        let code = try sample.highlighted(.cpp)
        #expect(code.tokens.filter { sample.source[$0.range] == "index" }.map(\.kind) == [.className, .className, .identifier])
        #expect(code.tokens.filter { sample.source[$0.range] == "entry" }.map(\.kind) == [.className, .className])
    }

    @Test("Members, templates and C++ operators", arguments: [
        HighlightingCase("auto operator<=>(const T&) const = default;", ["operator": .keyword, "<=>": .operator, "default": .keyword]),
        HighlightingCase("return (ptr->*fn)(obj.*field);", ["->*": .operator, ".*": .operator]),
        HighlightingCase("int **ptr; return **ptr;", ["*": .operator, "ptr": .identifier]),
        HighlightingCase("return this->size + p-> /*x*/ count + obj.Value;", ["size": .property, "count": .property, "Value": .property]),
        HighlightingCase("return p->count < max ? p->score : 0;", ["count": .property, "score": .property]),
        HighlightingCase("obj.string(); ptr->vector = obj.get();", ["string": .function, "vector": .property, "get": .function]),
        HighlightingCase("auto values() -> std::optional<std::vector<int>>;", ["std": .builtin, "optional": .builtin, "vector": .builtin]),
        HighlightingCase("auto build(int n) -> Result; auto n = get()->value;", ["Result": .className, "value": .property]),
        HighlightingCase("std::cout << std::string_view{text} << std::endl;", ["cout": .builtin, "string_view": .builtin, "endl": .builtin]),
        HighlightingCase("auto map = mine::optional; auto count = 0;", ["map": .identifier, "optional": .identifier, "count": .identifier]),
        HighlightingCase("auto p = std::make_unique<std::pair<int, int>>(a, b);", ["make_unique": .function, "pair": .builtin, ">>": .operator]),
        HighlightingCase("return obj.template get<0>(x) + ptr->read<value>();", ["get": .function, "read": .function, "template": .keyword]),
        HighlightingCase("return p->get /*field*/ () + pick<int> /*index*/ (1);", ["get": .function, "pick": .function]),
        HighlightingCase("return a < b && c > (d + 1);", ["a": .identifier, "c": .identifier, "&&": .operator]),
        HighlightingCase("return a<b && c>(d + 1);", ["a": .identifier, "c": .identifier]),
        HighlightingCase("auto p = build<partial;\r\nnext();", ["build": .identifier, "next": .function])
    ])
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.cpp)
    }
}
