//
//  PythonHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Python syntax highlighting")
struct PythonHighlightingRegressionTests {
    @Test("An unformatted string includes its prefix and delimiters", arguments: [
        #"r"say \"hello\" # still quoted""#,
        #"R'can\'t'"#,
        #"Br"header: \"value\"""#,
        "rB'''one\r\ntwo'''",
        "r\"\"\"first\n# second\nlast\"\"\"",
        "br\"\"\"bytes\r\nwith \"quotes\".\"\"\"",
        "U'café'",
        "'line\\\r\ncontinued'"
    ])
    func literals(_ literal: String) throws {
        let example = HighlightingCase("text = \(literal) # end\r\nprint(text)", [
            literal: .string, "# end": .comment, "print": .builtin
        ])
        try example.check(.python)
    }

    @Test("Formatted strings keep their prefix, fields and trailing code separate", arguments: [
        HighlightingCase("RF'''{{value}} {amount:.2f}'''", ["RF'''{{value}} ": .string, "amount": .identifier, ".2f": .string, "'''": .string]),
        HighlightingCase(#"f"{user["display_name"]!r}""#, ["f\"": .string, "user": .identifier, "\"display_name\"": .string, "!r": .operator, "\"": .string]),
        HighlightingCase(#"F'{", ".join(row['name'] for row in people)}'"#, ["F'": .string, "\", \"": .string, "join": .function, "'name'": .string, "for": .keyword, "'": .string]),
        HighlightingCase(#"f"{{{data["id"]:#06x}}}""#, ["f\"{{": .string, "data": .identifier, "\"id\"": .string, "#06x": .string, "}}\"": .string]),
        HighlightingCase(#"f"{value:{width}.{sizes["precision"]}f}""#, ["f\"": .string, "value": .identifier, "width": .identifier, ".": .string, "sizes": .identifier, "\"precision\"": .string, "f": .string, "\"": .string]),
        HighlightingCase(#"f"{ {"a": "}", "b": "{"}["b"] }""#, ["f\"": .string, "\"a\"": .string, "\"}\"": .string, "\"{\"": .string, "\"b\"": .string, "\"": .string]),
        HighlightingCase(#"f"{f"{row["name"]}!"}""#, ["f\"": .string, "row": .identifier, "\"name\"": .string, "!\"": .string, "\"": .string]),
        HighlightingCase("f\"{row[\r\n    \"key\"  # ignore } and \" here\r\n]}\"", ["f\"": .string, "row": .identifier, "\"key\"": .string, "# ignore } and \" here": .comment, "\"": .string]),
        HighlightingCase("f\"{\n    name.upper()\n}\"", ["f\"": .string, "name": .identifier, "upper": .function, "\"": .string]),
        HighlightingCase(#"fr"\{record["name"]}""#, ["fr\"\\": .string, "record": .identifier, "\"name\"": .string, "\"": .string]),
        HighlightingCase(#"t"Hello, {customer["name"]}!""#, ["t\"Hello, ": .string, "customer": .identifier, "\"name\"": .string, "!\"": .string]),
        HighlightingCase("Tr'path\\{name}'", ["Tr'path\\": .string, "name": .identifier, "'": .string]),
        HighlightingCase("rT\"\"\"first\n{second}\"\"\"", ["rT\"\"\"first\n": .string, "second": .identifier, "\"\"\"": .string])
    ])
    func formattedLiterals(_ literal: HighlightingCase) throws {
        var expected = literal.expectations
        expected["{"] = .operator
        expected["}"] = .operator
        expected["# end"] = .comment
        expected["print"] = .builtin
        try HighlightingCase("text = \(literal.source) # end\r\nprint(text)", expected).check(.python)
    }

    @Test("Prefix and escape handling stops at Python token boundaries", arguments: [
        HighlightingCase("r#\"notes\"\r\nready = True", ["r": .identifier, "#\"notes\"": .comment, "True": .boolean]),
        HighlightingCase("return B'abc' 'xyz'", ["return": .keyword, "B'abc'": .string, "'xyz'": .string]),
        HighlightingCase("bf'no' + ur'no'", ["bf": .identifier, "ur": .identifier, "'no'": .string]),
        HighlightingCase("pattern = R'first\\'\r\nprint(42)", ["R'first\\'": .string, "print": .builtin]),
        HighlightingCase("label = f\"{name", ["f\"": .string, "{": .operator, "name": .identifier]),
        HighlightingCase("label = f\"{name\r\nprint(1)", ["f\"": .string, "name": .identifier, "print": .builtin]),
        HighlightingCase("label = f\"{n:>8\nprint(2)", ["f\"": .string, "n": .identifier, ">8": .string, "print": .builtin]),
        HighlightingCase("doc = Fr'''{row['key']}\r\n", ["Fr'''": .string, "row": .identifier, "'key'": .string, "}": .operator, "\r\n": .string])
    ])
    func boundaries(_ example: HighlightingCase) throws {
        try example.check(.python)
    }

    @Test("Soft keywords depend on the surrounding statement", arguments: [
        HighlightingCase("match = re.match(pattern, text)", ["match": .identifier, "re": .identifier]),
        HighlightingCase("result = re.match(pattern, text)", ["match": .function]),
        HighlightingCase("case: str = event.case", ["case": .identifier]),
        HighlightingCase("if row.case == 'ready': pass", ["case": .property, "pass": .keyword]),
        HighlightingCase("match(key, 'x:y') # note: ordinary call", ["match": .function]),
        HighlightingCase("match result:\n    case (\n        'start', name\n    ): pass", ["match": .keyword, "case": .keyword]),
        HighlightingCase("match(event):\r\n    case Point(x, y) if x > 0:", ["match": .keyword, "case": .keyword, "Point": .className, "if": .keyword]),
        HighlightingCase("match record:\n    case {'name': name}:\n        return name\n    case _: pass", ["match": .keyword, "case": .keyword, "_": .keyword]),
        HighlightingCase("case Command('pair', [x, _]) if ready(x): pass", ["case": .keyword, "_": .keyword, "ready": .function]),
        HighlightingCase("case point if _: pass", ["case": .keyword, "_": .identifier]),
        HighlightingCase("for _ in range(3): pass", ["_": .identifier]),
        HighlightingCase("type pair[T] = tuple[T, T]", ["type": .keyword, "pair": .className, "tuple": .builtin]),
        HighlightingCase("kind = type(item)\nother = kind", ["type": .builtin, "item": .identifier, "other": .identifier]),
        HighlightingCase("class list:\n    def print(self): pass", ["list": .className, "print": .function]),
        HighlightingCase("def match(case): return case", ["match": .function, "case": .identifier])
    ])
    func softKeywords(_ example: HighlightingCase) throws {
        try example.check(.python)
    }

    @Test("Declarations, members and Python built-ins", arguments: [
        HighlightingCase("@functools.lru_cache(maxsize=32)\nasync def café(): pass", ["@functools.lru_cache": .attribute, "maxsize": .identifier, "café": .function]),
        HighlightingCase("    @property\r\n    def id(self): return self.id", ["@property": .attribute, "id": .function]),
        HighlightingCase("return obj.id, obj.type, obj.format(value)", ["id": .property, "type": .property, "format": .function]),
        HighlightingCase("def describe(id: int, format='hex'): pass", ["id": .identifier, "format": .identifier, "int": .builtin]),
        HighlightingCase("def greet(name: str = 'world', count: int | float = 1): pass", ["str": .builtin, "int": .builtin, "float": .builtin]),
        HighlightingCase("def f(x: int = 1, y: float = 2.0) -> str:", ["int": .builtin, "float": .builtin, "str": .builtin]),
        HighlightingCase("x: int = 2\nformat = 'hex'", ["int": .builtin, "format": .identifier]),
        HighlightingCase("def f(\n    id:\n        int = 1,\n    value: str |\n        float = 2.0,\n): pass", ["id": .identifier, "int": .builtin, "str": .builtin, "float": .builtin]),
        HighlightingCase("types = {int: 'integer', str: 'text'}", ["int": .builtin, "str": .builtin]),
        HighlightingCase("view = memoryview(bytearray(8))", ["memoryview": .builtin, "bytearray": .builtin]),
        HighlightingCase("await anext(aiter(stream))", ["await": .keyword, "anext": .builtin, "aiter": .builtin]),
        HighlightingCase("if __name__ == '__main__': raise ValueError('invalid')", ["__name__": .builtin, "ValueError": .className])
    ])
    func names(_ example: HighlightingCase) throws {
        try example.check(.python)
    }

    @Test("Python operators and numeric boundaries", arguments: [
        HighlightingCase("if (size := len(items) // 2): size //= 4", [":=": .operator, "//": .operator, "//=": .operator]),
        HighlightingCase("out = matrix@vector\nweights @= scale", ["@": .operator, "vector": .identifier, "@=": .operator]),
        HighlightingCase("data[::-1] + end--offset", [":": .operator, "-": .operator, "offset": .identifier]),
        HighlightingCase("value = 1.e-3 + 2. + .5j + 2J + 12_000.5e+2j", ["1.e-3": .number, "2.": .number, ".5j": .number, "2J": .number, "12_000.5e+2j": .number]),
        HighlightingCase("valid = 3..is_integer() and 1.j.imag == 1", ["3.": .number, "is_integer": .function, "1.j": .number, "imag": .property]),
        HighlightingCase("count = 0xFF.bit_count() + 0x_FF", ["0xFF": .number, "bit_count": .function, "0x_FF": .number])
    ])
    func operatorsAndNumbers(_ example: HighlightingCase) throws {
        try example.check(.python)
    }
}
