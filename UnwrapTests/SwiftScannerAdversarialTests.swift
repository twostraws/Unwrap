//
//  SwiftScannerAdversarialTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Swift scanner recovery under load")
struct SwiftScannerAdversarialTests {
    // These fragments used to take tens of seconds to scan. Allow plenty of headroom
    // for a loaded simulator, and only measure highlighting, never the assertions.
    private func highlight(_ source: String) throws -> HighlightedCode {
        let highlighter = SyntaxHighlighter()
        let start = ContinuousClock.now
        let result = try highlighter.highlight(source, language: .swift)
        #expect(start.duration(to: .now) < .seconds(5))
        return result
    }

    @Test("Unmatched hashes still leave a directive or raw literal intact")
    func unmatchedHashes() throws {
        let hashes = String(repeating: "#", count: 24_576)
        let literal = hashes + "\"a\"" + hashes
        let regex = hashes + "/[b]/" + hashes
        let source = hashes + "if DEBUG\n" + literal + "\n" + regex + "\n#endif"
        let code = try highlight(source)
        #expect(code.tokens.map(\.kind) == [.directive, .className, .string, .regex, .directive])
        let spellings = code.tokens.map { source[$0.range] }
        #expect(spellings.elementsEqual(["#if", "DEBUG", literal, regex, "#endif"]) { $0 == $1 })
    }

    @Test("Delimiters in an interpolation recover after a long run of stray hashes")
    func hashesInInterpolation() throws {
        let source = "\"a \\(" + String(repeating: "#", count: 16_384) + " + 7) b\"\n42"
        let code = try highlight(source)
        #expect(code.tokens.map { String(source[$0.range]) } == ["\"a ", "\\(", "+", "7", ")", " b\"", "42"])
        #expect(code.tokens.last?.scopes == ["source.swift", "number"])
    }

    @Test("Nested conditions share lookahead and still distinguish trailing closures", arguments: [true, false])
    func nestedConditions(complete: Bool) throws {
        let count = 4_096
        let body = #"if items.contains { $0 == "}" } { run() }"#
        let source = String(repeating: "if flag { ", count: count) + body + String(repeating: " }", count: complete ? count : 0)
        let code = try highlight(source)
        #expect(code.tokens.count { $0.kind == .identifier && source[$0.range] == "flag" } == count)
        #expect(code.tokens.filter { $0.kind == .function }.map { String(source[$0.range]) } == ["contains", "run"])
    }

    @Test("Failed regex classes do not hide later regexes or division")
    func repeatedRegexClasses() throws {
        let source = String(repeating: "/[", count: 16_384) + " = /safe/\nlet pattern = /[a/b]+/\nlet x = 8 / 2"
        let code = try highlight(source)
        #expect(code.tokens.filter { $0.kind == .regex }.map { String(source[$0.range]) } == ["/safe/", "/[a/b]+/"])
        #expect(code.tokens.last?.kind == .number)
    }
}
