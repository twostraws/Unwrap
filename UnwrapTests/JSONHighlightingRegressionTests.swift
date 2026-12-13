//
//  JSONHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("JSON highlighting regressions")
struct JSONHighlightingRegressionTests {
    @Test("Numbers include their sign, fraction and exponent", arguments: [
        HighlightingCase("-42", ["-42": .number]),
        HighlightingCase("[0,-0,-0.00,0.125]", ["0": .number, "-0": .number, "-0.00": .number, "0.125": .number]),
        HighlightingCase(#"{"x":-12.34e-56,"y":-7E+03}"#, ["-12.34e-56": .number, "-7E+03": .number]),
        HighlightingCase("[1e0,0E-2,3.2e+1]", ["1e0": .number, "0E-2": .number, "3.2e+1": .number]),
        HighlightingCase("123456789012345678901234567890e400", ["123456789012345678901234567890e400": .number])
    ])
    func numbers(_ sample: HighlightingCase) throws {
        try sample.check(.json)
    }

    @Test("Invalid or unfinished values never produce partial numbers, booleans or null", arguments: [
        "01, -007, 00.1, +1, .5, -.5, 1.",
        "0xff, 0b10, 0o77, 1_000, 10ms, 7n, Infinity, -Infinity, NaN",
        "-, -1., 1e, 2E-, 3e+, 4e--5, 6.7.8",
        "٣, ０, ½, 十, 3², 1e４",
        "tru, True, FALSE, NULL, nullish, true0, false!, null?, true-false"
    ])
    func invalidScalars(_ invalid: String) throws {
        let sample = HighlightingCase("[\(invalid),42,true,null]", [:])
        let code = try sample.highlighted(.json)
        let values = code.tokens.filter { [.number, .boolean, .keyword].contains($0.kind) }
        #expect(values.map { String(code.source[$0.range]) } == ["42", "true", "null"])
    }

    @Test("Quoted keys and values preserve escapes, Unicode and embedded punctuation", arguments: [
        HighlightingCase(#"{"a\"b":"say \"hi\""}"#, [#""a\"b""#: .property, #""say \"hi\"""#: .string]),
        HighlightingCase(#"{"\\":"C:\\tmp\\","ok":true}"#, [#""\\""#: .property, #""C:\\tmp\\""#: .string, #""ok""#: .property]),
        HighlightingCase(#"{"\u0061":"\b\f\n\r\t\/\uD834\uDD1E"}"#, [#""\u0061""#: .property, #""\b\f\n\r\t\/\uD834\uDD1E""#: .string]),
        HighlightingCase(#"{"":"https://host/{id}?tags=[1,2]"}"#, ["\"\"": .property, #""https://host/{id}?tags=[1,2]""#: .string]),
        HighlightingCase("{\"café\"\r\n\t: \"日本語\"}", ["\"café\"": .property, "\"日本語\"": .string]),
        HighlightingCase("{\"\u{301}a\":\"\u{301}b\"}", ["\"\u{301}a\"": .property, "\"\u{301}b\"": .string]),
        HighlightingCase("{\"x\u{600}\":false}", ["\"x\u{600}\"": .property, "false": .boolean]),
        HighlightingCase("[\"a\u{85}b\u{2028}c\u{2029}d\",true]", ["\"a\u{85}b\u{2028}c\u{2029}d\"": .string, "true": .boolean])
    ])
    func strings(_ sample: HighlightingCase) throws {
        try sample.check(.json)
    }

    @Test("Incomplete strings stop at physical line endings or the end of the input", arguments: [
        HighlightingCase("{\"key\":\"last\\", ["\"key\"": .property, "\"last\\": .string]),
        HighlightingCase("\"broken\\\r\n\"next\":false", ["\"broken\\": .string, "\"next\"": .property, "false": .boolean]),
        HighlightingCase("\"missing\n: null", ["\"missing": .string, "null": .keyword]),
        HighlightingCase("\"open\r\"closed\"", ["\"open": .string, "\"closed\"": .string])
    ])
    func partialStrings(_ sample: HighlightingCase) throws {
        try sample.check(.json)
    }

    @Test("Only structural punctuation outside strings gets operator tokens")
    func nestedObjects() throws {
        let sample = HighlightingCase(#"{"null":["null",{"a:b":"{},[]"},false,null]}"#, [:])
        let code = try sample.highlighted(.json)
        let punctuation = code.tokens.filter { $0.kind == .operator }
        #expect(punctuation.map { code.source[$0.range] } == ["{", ":", "[", ",", "{", ":", "}", ",", ",", "]", "}"])
        #expect(code.tokens.filter { $0.kind != .operator }.map(\.kind) == [.property, .string, .property, .string, .boolean, .keyword])
    }
}
