//
//  SwiftAdditionalHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Swift literal and member boundaries")
struct SwiftLiteralHighlightingTests {
    @Test("A hexadecimal fraction needs a binary exponent", arguments: [
        HighlightingCase("let text = 0xFF.description", ["0xFF": .number, ".": .operator, "description": .property]),
        HighlightingCase("0xF.byteSwapped", ["0xF": .number, "byteSwapped": .property]),
        HighlightingCase("0x2.advanced(by: 1)", ["0x2": .number, "advanced": .function, "by": .identifier]),
        HighlightingCase(#""Value: \(0xC.distance(to: 5))""#, ["0xC": .number, "distance": .function]),
        HighlightingCase("0xA.FeP-3 + 0xFp+4", ["0xA.FeP-3": .number, "0xFp+4": .number]),
        HighlightingCase("0x1.e6p-1...0x2.Fp+2", ["0x1.e6p-1": .number, "...": .operator, "0x2.Fp+2": .number])
    ])
    func hexadecimalMembers(_ sample: HighlightingCase) throws {
        try sample.check(.swift)
    }

    @Test("Nested tuple positions stay separate from floating-point literals", arguments: [
        HighlightingCase("let item = pair.0.1", ["0": .number, "1": .number]),
        HighlightingCase("return point?.1.0.description", ["?.": .operator, "1": .number, "0": .number, "description": .property]),
        HighlightingCase("let values = pairs.map { $0.0.1 }", ["$0": .variable, "0": .number, "1": .number]),
        HighlightingCase("let range = 0.1..<2.5", ["0.1": .number, "..<": .operator, "2.5": .number])
    ])
    func tuplePositions(_ sample: HighlightingCase) throws {
        try sample.check(.swift)
    }

    @Test("Member access after a specialization starts a new operator", arguments: [
        HighlightingCase("let value = Optional<Int>.none", [">": .operator, ".": .operator, "none": .property]),
        HighlightingCase("let value = Optional<Array<Int>>.none", [">>": .operator, ".": .operator, "none": .property]),
        HighlightingCase("let value = Box<Int>.default", ["default": .property]),
        HighlightingCase("let value = Box<Int>.make()", ["make": .function, ".": .operator]),
        HighlightingCase("user?.name ?? fallback", ["?.": .operator, "name": .property, "??": .operator])
    ])
    func genericMembers(_ sample: HighlightingCase) throws {
        try sample.check(.swift)
    }

    @Test("Only ASCII digits start number literals in Swift", arguments: [
        HighlightingCase("let 一度 = 1", ["一度": .identifier, "1": .number]),
        HighlightingCase("let ٣ = 3", ["٣": .identifier, "3": .number]),
        HighlightingCase("let ３ = 3", ["３": .identifier, "3": .number]),
        HighlightingCase("let ½ = 0.5", ["½": .identifier, "0.5": .number]),
        HighlightingCase("func ⅓() -> Double { 1 / 3 }", ["⅓": .function, "/": .operator])
    ])
    func unicodeNames(_ sample: HighlightingCase) throws {
        try sample.check(.swift)
    }

    @Test("Unicode operator names retain their exact spelling", arguments: [
        HighlightingCase("infix operator ±", ["±": .operator]),
        HighlightingCase("prefix operator √", ["√": .operator]),
        HighlightingCase("let total = distance ÷ time", ["distance": .identifier, "÷": .operator, "time": .identifier]),
        HighlightingCase("let sum = a ⊕+ b", ["⊕+": .operator]),
        HighlightingCase("let value = a → b", ["→": .operator])
    ])
    func unicodeOperators(_ sample: HighlightingCase) throws {
        try sample.check(.swift)
    }

    @Test("Quotes at the start of a raw string can be part of its contents", arguments: [
        "#\"\"\"Hello\"#",
        "#\"\"\"\"#",
        "##\"\"\"Hello\"##",
        "#\"\"\"\r\nHello\r\n\"\"\"#"
    ])
    func rawStrings(_ literal: String) throws {
        let source = "let text = \(literal)\r\nlet answer = 42"
        try HighlightingCase(source, [literal: .string, "answer": .identifier, "42": .number]).check(.swift)
    }

    @Test("Interpolation skips a nested raw string containing a closing parenthesis")
    func nestedRawString() throws {
        let literal = "#\"\"\")\"#"
        let source = "let text = \"\\(\(literal).count) items\""
        try HighlightingCase(source, [literal: .string, "count": .property, " items\"": .string]).check(.swift)
    }

    @Test("Multiline interpolation highlights closure code, nested strings and the next statement")
    func multilineInterpolation() throws {
        let source = #"""
        let message = """
        Values: \(items.map {
            "n=\($0)"
        }.joined(separator: ", "))
        Count: \(items.count)
        """
        let next = 42
        """#
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        let expectedByDepth: [[String: SyntaxTokenKind]] = [
            ["\"\"\"\nValues: ": .string, "\nCount: ": .string, "\n\"\"\"": .string, "next": .identifier, "42": .number],
            ["map": .function, "\"n=": .string, "joined": .function, "\", \"": .string, "count": .property],
            ["$0": .variable]
        ]
        for (depth, expected) in expectedByDepth.enumerated() {
            for (text, kind) in expected {
                let token = try #require(result.tokens.first { source[$0.range] == text })
                #expect(token.kind == kind)
                #expect(token.scopes.count { $0 == "interpolation" } == depth)
            }
        }
    }

    @Test("A single-line string can interpolate a nested multiline literal")
    func nestedMultilineString() throws {
        let literal = "\"\"\"\nvalue\n\"\"\""
        let source = "let text = \"\\(\(literal).count) items\""
        try HighlightingCase(source, [literal: .string, "count": .property, " items\"": .string]).check(.swift)
    }

    @Test("An unfinished single-line interpolation ends before the next statement", arguments: [
        "\"Value: \\(name\n", "#\"Value: \\#(name\r\n", "\"Value: \\(name // pending\n"
    ])
    func unfinishedInterpolation(_ prefix: String) throws {
        let source = "let message = " + prefix + "let next = 42"
        let result = try HighlightingCase(source, [:]).highlighted(.swift)
        let name = try #require(result.tokens.first { source[$0.range] == "name" })
        let next = try #require(result.tokens.first { source[$0.range] == "next" })
        #expect(name.scopes == ["source.swift", "interpolation", "identifier"])
        #expect(next.scopes == ["source.swift", "identifier"])
        #expect(result.tokens.last?.scopes == ["source.swift", "number"])
    }

    @Test("Deep interpolation bounds scope growth and preserves following code", arguments: [true, false])
    func deepInterpolation(balanced: Bool) throws {
        let maximumDepths = try [32, 64].map { depth in
            let start = String(repeating: "\"\\(", count: depth)
            let end = balanced ? String(repeating: ")\"", count: depth) : ""
            let source = "let value = \(start)name\(end)\nlet next = 42"
            let result = try HighlightingCase(source, [:]).highlighted(.swift)
            let next = try #require(result.tokens.first { source[$0.range] == "next" })
            #expect(next.scopes == ["source.swift", "identifier"])
            #expect(result.tokens.last?.scopes == ["source.swift", "number"])
            return result.tokens.map(\.scopes.count).max()
        }
        #expect(maximumDepths.first == maximumDepths.last)
    }

    @Test("A missing closing backtick cannot hide the next declaration", arguments: ["\n", "\r\n"])
    func unfinishedEscapedName(_ newline: String) throws {
        let source = "let `unfinished\(newline)let `class` = 42"
        try HighlightingCase(source, ["`unfinished": .identifier, "`class`": .identifier, "42": .number]).check(.swift)
    }

    @Test("Conditions can start with bare regex literals", arguments: [
        "if /[a-z]+/.accepts(name) { print(name) }",
        "guard /[a-z]+/.accepts(name) else { return }",
        "while /[a-z]+/.accepts(name) { break }",
        "switch /[a-z]+/.accepts(name) { default: break }"
    ])
    func regexConditions(_ source: String) throws {
        try HighlightingCase(source, ["/[a-z]+/": .regex, "accepts": .function, "name": .identifier]).check(.swift)
    }

    @Test("Member names matching keywords cannot introduce regex literals", arguments: ["if", "return"])
    func divisionAfterMember(_ name: String) throws {
        let source = "let ratio = item.\(name)/2/3"
        try HighlightingCase(source, [name: .property, "/": .operator, "2": .number, "3": .number]).check(.swift)
    }
}
