//
//  ExtensionTests.swift
//  UnwrapTests
//
//  Created by Paul Hudson on 09/08/2018.
//  Copyright © 2019 Hacking with Swift.
//

import Foundation
import Testing

@testable import Unwrap

@Suite("String and date extensions")
struct ExtensionTests {
    // Swift Testing evaluates parameterized arguments outside the main actor
    // while registering tests, so these fixture values must be nonisolated.
    nonisolated struct SameDayExpectation {
        let timeInterval: TimeInterval
        let expectedResult: Bool
    }

    nonisolated struct StringCountExpectation {
        let input: String
        let expectedCount: Int
    }

    nonisolated struct StringTransformationExpectation {
        let input: String
        let expectedOutput: String
    }

    private nonisolated enum Fixtures {
        static let sameDayExpectations = [
            SameDayExpectation(timeInterval: 0, expectedResult: true),
            SameDayExpectation(timeInterval: 100_000, expectedResult: false)
        ]

        static let lineCountExpectations = [
            StringCountExpectation(input: "Hello", expectedCount: 1),
            StringCountExpectation(input: "Hello\nworld", expectedCount: 2),
            StringCountExpectation(input: "Hello\ndarkness\nmy\nold\nfriend", expectedCount: 5)
        ]

        static let anonymizationExpectations = [
            StringTransformationExpectation(
                input:
                    "func sumOfFactors(for number: Int) -> Int {\n\tvar sum = 0\n\tfor i in 1...number {\n\t\tif number % i == 0 {\n\t\t\tsum += i\n\t\t}\n\t}\n\treturn sum\n}\nlet sum = sumOfFactors(for: 100)",
                expectedOutput:
                    "func #1#(%1%: Int) -> Int {\nvar &1& = 0\nfor @1@ in 1 ... %1% {\nif %1% % @1@ == 0 {\n&1& += @1@\n}\n}\nreturn &1&\n}\nlet &1& = #1#(for: 100)"
            ),
            StringTransformationExpectation(
                input: "for i in Range(1...100) {",
                expectedOutput: "for @1@ in 1 ... 100 {"
            ),
            StringTransformationExpectation(
                input: "for i in (1...100) {",
                expectedOutput: "for @1@ in 1 ... 100 {"
            ),
            StringTransformationExpectation(
                input: "var array:[Int]=[]",
                expectedOutput: "var &1& = [Int]()"
            ),
            StringTransformationExpectation(
                input: "var words : [String] = []",
                expectedOutput: "var &1& = [String]()"
            ),
            StringTransformationExpectation(input: "var count=0", expectedOutput: "var &1&=0"),
            StringTransformationExpectation(input: "func a", expectedOutput: "func #1#"),
            StringTransformationExpectation(input: "…", expectedOutput: "..."),
            StringTransformationExpectation(
                input: "for i in (1…100) {",
                expectedOutput: "for @1@ in 1 ... 100 {"
            ),
            // Taking the parentheses off a range must not join it to the words on either side.
            StringTransformationExpectation(
                input: "for i in(1...100)where i > 5 {",
                expectedOutput: "for @1@ in 1 ... 100 where @1@ > 5 {"
            ),
            // Spaces just inside parentheses and square brackets are a matter of style.
            StringTransformationExpectation(
                input: "print( numbers[ 0 ] )",
                expectedOutput: "print(numbers[0])"
            ),
            StringTransformationExpectation(
                input: "let doubled = numbers.map( { $0 * 2 } )",
                expectedOutput: "let &1& = numbers.map{\n$0 * 2\n}"
            ),
            StringTransformationExpectation(
                input: "var doubled : [ Int ] = [ ]",
                expectedOutput: "var &1& = [Int]()"
            ),
            // A function keeps its own name when a parameter or a value inside it has the same one.
            StringTransformationExpectation(
                input: "func square(square: Int) -> Int {\n\treturn square * square\n}",
                expectedOutput: "func #1#(%1%: Int) -> Int {\nreturn %1% * %1%\n}"
            ),
            StringTransformationExpectation(
                input: "func square(of square: Int) -> Int {\n\treturn square * square\n}",
                expectedOutput: "func #1#(%1%: Int) -> Int {\nreturn %1% * %1%\n}"
            ),
            StringTransformationExpectation(
                input: "func square(number: Int) -> Int {\n\tlet square = number * number\n\treturn square\n}",
                expectedOutput: "func #1#(%1%: Int) -> Int {\nlet &1& = %1% * %1%\nreturn &1&\n}"
            ),
            StringTransformationExpectation(
                input: "func count(limit: Int) -> Int {\n\tvar sum = 0\n\tfor count in 1...limit {\n\t\tsum += count\n\t}\n\treturn sum\n}",
                expectedOutput: "func #1#(%1%: Int) -> Int {\nvar &1& = 0\nfor @1@ in 1 ... %1% {\n&1& += @1@\n}\nreturn &1&\n}"
            ),
            // The evaluator turns optionalreturn into an optional return, so it must survive anonymizing.
            StringTransformationExpectation(
                input: "words.map {optionalreturn $0.uppercased()}",
                expectedOutput: "words.map {\noptionalreturn $0.uppercased()\n}"
            )
        ]

        static let guardStatementExpectations = [
            StringTransformationExpectation(
                input: "guard s==a else { \n return                \n  }\nreturn somethingelse\n}",
                expectedOutput: "guard s==a else { return }\nreturn somethingelse\n}"
            ),
            StringTransformationExpectation(
                input:
                    "guardinput1else {  \n return              something       \n   }\nreturn somethingelse\n}",
                expectedOutput: "guardinput1else { return something }\nreturn somethingelse\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard input1.uppercased() != input2.uppercased() else {  \n return              something       \n   }\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard input1.uppercased() != input2.uppercased() else { return something }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard input1.uppercased() != input2.uppercased() else {  \n return        \n   }\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard input1.uppercased() != input2.uppercased() else { return }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard input1.uppercased() !=&|\n input2.uppercased() else {\nreturn true\n}\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard input1.uppercased() !=&|\n input2.uppercased() else { return true }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else {\nreturn true\n}\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else { return true }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { \n return                \n  }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else {  \n   return true \n }\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { return }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else { return true }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { \n return                \n  }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else {  \n   return  \n }\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { return }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else { return }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { \n     continue                \n  }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else {  \n   return  \n }\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { continue }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else { return }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { \n     continue                \n  }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else {  \n   return    true   \n }\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { continue }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else { return true }\nreturn false\n}"
            ),
            StringTransformationExpectation(
                input:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { \n     continue                \n  }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else {  \n   return    true   \n }\nreturn false\nguard s==a else { \n     continue                \n  }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else {  \n   return    true   \n }\nreturn false\n}",
                expectedOutput:
                    "func myFunction(input1:String,input2:String) -> Bool{\nguard s==a else { continue }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else { return true }\nreturn false\nguard s==a else { continue }\nif number == 8 {\nprint()\n} else {\nprint(\"something\")\n}\nguard input1.uppercased() !=&|\n input2.uppercased() else { return true }\nreturn false\n}"
            )
        ]
    }

    @Test("Same-day detection", arguments: Fixtures.sameDayExpectations)
    func sameDay(expectation: SameDayExpectation) {
        let date = Date(timeIntervalSinceReferenceDate: 750_000_000)
        let comparison = date.addingTimeInterval(expectation.timeInterval)

        #expect(date.isSameDay(as: comparison) == expectation.expectedResult)
    }

    @Test("Day differences from one through ten", arguments: 1...10)
    func daysBetween(dayCount: Int) throws {
        let date = Date(timeIntervalSinceReferenceDate: 750_000_000)
        let futureDate = try #require(
            Calendar.current.date(byAdding: .day, value: dayCount, to: date))

        #expect(date.days(between: futureDate) == dayCount)
    }

    @Test("Splitting strings into lines", arguments: Fixtures.lineCountExpectations)
    func stringLines(expectation: StringCountExpectation) {
        #expect(expectation.input.lines.count == expectation.expectedCount)
    }

    @Test("Anonymizing and homogenizing code", arguments: Fixtures.anonymizationExpectations)
    func codeAnonymization(expectation: StringTransformationExpectation) {
        #expect(expectation.input.toAnonymizedVariables() == expectation.expectedOutput)
    }

    @Test("Homogenizing guard statements", arguments: Fixtures.guardStatementExpectations)
    func guardStatements(expectation: StringTransformationExpectation) {
        #expect(expectation.input.homogenizeGuardStatements() == expectation.expectedOutput)
    }
}
