//
//  CommonHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Language boundaries in the shared scanner")
struct CommonHighlightingRegressionTests {
    @Test("A range endpoint or spread operand is not a member lookup", arguments: [
        (SyntaxLanguage.kotlin, "val xs = first..limit"),
        (.rust, "let part = &items[..limit];"),
        (.ruby, "xs = first..limit"),
        (.ruby, "xs = first...limit"),
        (.cSharp, "var xs = items[first..limit];"),
        (.cSharp, "int[] xs = [..limit];"),
        (.dart, "final xs = [...limit];")
    ])
    func rangeNames(language: SyntaxLanguage, source: String) throws {
        try HighlightingCase(source, ["limit": .identifier]).check(language)
    }

    @Test("Dart cascades and JavaScript numeric members retain their properties")
    func memberDots() throws {
        try HighlightingCase("item..name = value;", ["name": .property]).check(.dart)
        try HighlightingCase("const x = 1..value", ["value": .property]).check(.javascript)
    }

    @Test("A Rust raw-string opener must not swallow another language's code", arguments: [
        (SyntaxLanguage.java, "return r#\"a\"; int count = 1;", "count"),
        (.javascript, "const r = 0; r#\"a\"; const count = 1;", "count"),
        (.python, "r#\"comment\"\ncount = 1", "count"),
        (.dart, "final text = r\"\"\"one \" two\"\"\"; var count = 1;", "count")
    ])
    func rawStringBoundaries(language: SyntaxLanguage, source: String, name: String) throws {
        try HighlightingCase(source, [name: .identifier, "1": .number]).check(language)
    }

    @Test("Declaration words do not affect unrelated identifiers", arguments: [
        (SyntaxLanguage.java, "return type + count;"),
        (.javascript, "const type = count;"),
        (.python, "value = type(count)"),
        (.go, "name := record; count := 2"),
        (.cpp, "object.count")
    ])
    func declarationBoundaries(language: SyntaxLanguage, source: String) throws {
        try HighlightingCase(source, ["count": language == .cpp ? .property : .identifier]).check(language)
    }

    @Test("Only language-specific numeric suffixes belong to literals", arguments: [
        (SyntaxLanguage.python, "42and True", "42", "and"),
        (.sql, "SELECT 42FROM people", "42", "FROM"),
        (.javascript, "0x10.toString()", "0x10", "toString"),
        (.cSharp, "0xF.Equals(v)", "0xF", "Equals"),
        (.rust, "0xff.abs()", "0xff", "abs"),
        (.kotlin, "0x7F.dec()", "0x7F", "dec")
    ])
    func numericBoundaries(language: SyntaxLanguage, source: String, number: String, following: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(language)
        #expect(result.tokens.contains { $0.kind == .number && source[$0.range] == number })
        #expect(result.tokens.contains { $0.kind != .number && source[$0.range] == following })
    }

    @Test("Complete floating-point literals stay in one token", arguments: [
        (SyntaxLanguage.c, "0x1.p-3f"),
        (.cpp, "1'024.5_km"),
        (.java, "3.e+1D"),
        (.go, "0x.8p+1i"),
        (.lua, "0x1.p2"),
        (.python, "3.e4j"),
        (.javascript, "1.e-2"),
        (.typescript, "3."),
        (.php, "42."),
        (.rust, "2."),
        (.sql, "1.e4")
    ])
    func fractionalNumbers(language: SyntaxLanguage, number: String) throws {
        try HighlightingCase(number, [number: .number]).check(language)
    }

    @Test("Repeated digit separators can appear inside a number", arguments: [
        (SyntaxLanguage.java, "123__456L"),
        (.java, "0xCA__FEL"),
        (.dart, "100__000_000__000_000"),
        (.dart, "0xFF__00")
    ])
    func digitSeparators(language: SyntaxLanguage, number: String) throws {
        try HighlightingCase(number, [number: .number]).check(language)
    }

    @Test("Unicode identifiers with numeric values are not decimal literals", arguments: [
        SyntaxLanguage.javascript, .java, .go, .python, .rust
    ])
    func numericLetters(language: SyntaxLanguage) throws {
        try HighlightingCase("十 = 5", ["十": .identifier, "5": .number]).check(language)
    }
}
