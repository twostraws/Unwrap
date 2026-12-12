//
//  FreeCodingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Free Coding grading")
struct FreeCodingRegressionTests {
    typealias Answer = FreeCodingAnswerFixtures.LearnerAnswer
    typealias Question = FreeCodingAnswerFixtures.Question

    @Test("Equivalent whitespace and comments cannot change a correct answer", arguments: [
        Answer(question: Question.square, summary: "Compact multiplication", code: "func square(_ n: Int) -> Int { n*n }"),
        Answer(question: Question.doubleNumbers, summary: "Operator and comment", code: "let doubled =/* double */ numbers.map { $0 * 2 }"),
        Answer(question: Question.doubleNumbers, summary: "Declaration and comment", code: "let /* double */ doubled = numbers.map { $0 * 2 }")
    ])
    func validAnswer(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("Learners can print the result or try their function more than once", arguments: [
        Answer(question: Question.doubleNumbers, summary: "Print the computed result", code: "let doubled = numbers.map { $0 * 2 }\nprint(doubled)"),
        Answer(question: Question.square, summary: "Two examples", code: "func square(_ n: Int) -> Int { n*n }\nprint(square(2))\nprint(square(3))"),
        Answer(question: Question.square, summary: "Blank line between examples", code: "func square(_ n: Int) -> Int { n*n }\nprint(square(2))\n\nprint(square(3))"),
        Answer(question: Question.square, summary: "Comment between examples", code: "func square(_ n: Int) -> Int { n*n }\nprint(square(2))\n// Try another\nprint(square(3))"),
        Answer(question: Question.square, summary: "Sample with a semicolon", code: "func square(_ n: Int) -> Int { n*n }\nprint(square(2));")
    ])
    func sampleOutput(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("Unrelated calls cannot pass as sample output", arguments: [
        "bogus()",
        "print(square(2)); unknown()",
        "print(other(2))"
    ])
    func unrelatedCall(call: String) throws {
        let answer = Answer(question: Question.square, summary: call, code: "func square(_ n: Int) -> Int { n*n }\n\(call)")
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("A fragment or literal cannot stand in for a solution", arguments: [
        Answer(question: Question.evenNumbers, summary: "Int result instead of array", code: "let evens = (1...100).filter { $0 % 2 == 0 }.count"),
        Answer(question: Question.square, summary: "Source inside a string", code: #"let note = "func square(_ n: Int) -> Int { n * n }""#),
        Answer(question: Question.countFives, summary: "Print inside a comment", code: "let total =/*print(numbers.filter { $0 == 5 }.count)*/0"),
        Answer(question: Question.findTerrys, summary: "Wrong capitalization in a string", code: #"let terrys = names.filter { $0.hasPrefix("terry") }"#),
        Answer(question: Question.joinStrings, summary: "Extra space in the result", code: #"func join(_ a: String, _ b: String) -> String { "\(a) \(b)" }"#),
        Answer(question: Question.playerScore, summary: "Observer on a constant", code: #"""
            struct Player {
                let score: Int {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#)
    ])
    func invalidAnswer(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }
}
