//
//  FreeCodingAnswerTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

/// Types realistic learner answers into the Free Coding questions that ship in the app, so changes to
/// FreeCoding.json or the evaluator can't quietly start rejecting good Swift or accepting broken Swift.
@Suite("Free Coding learner answers", .serialized)
struct FreeCodingAnswerTests {
    typealias LearnerAnswer = FreeCodingAnswerFixtures.LearnerAnswer

    @Test("Correct answers written in different styles are accepted", arguments: FreeCodingAnswerFixtures.accepted)
    func acceptedAnswer(answer: LearnerAnswer) throws {
        #expect(try answer.submit() == .correct, "This answer should be correct:\n\(answer.code)")
    }

    @Test("Answers that don't solve the problem are rejected", arguments: FreeCodingAnswerFixtures.rejected)
    func rejectedAnswer(answer: LearnerAnswer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "This answer should be wrong:\n\(answer.code)")
    }

    @Test("Writing return explicitly is accepted", arguments: FreeCodingAnswerFixtures.explicitReturn)
    func explicitReturn(answer: LearnerAnswer) throws {
        #expect(try answer.submit() == .correct, "This answer should be correct:\n\(answer.code)")
    }

    @Test("An optionalreturn marker accepts code with or without return")
    func optionalReturnMarker() {
        let evaluator = FreeCodingEvaluator()
        let acceptedAnswers = ["func double(number:Int) -> Int{\noptionalreturn number * 2\n}"]
        let correctAnswers = [
            "func double(n: Int) -> Int {\n    n * 2\n}",
            "func double(n: Int) -> Int {\n    return n * 2\n}",
            "func double(n: Int) -> Int { return n * 2 }"
        ]
        let wrongAnswers = [
            // The marker belongs to the answer bank; it isn't something learners can type.
            "func double(n: Int) -> Int {\n    optionalreturn n * 2\n}",
            "func double(n: Int) -> Int {\n    returnn * 2\n}"
        ]

        for answer in correctAnswers {
            let result = evaluator.evaluate(answer: answer, startingCode: "", acceptedAnswers: acceptedAnswers)
            #expect(result.isCorrect, "This answer should be correct: \(answer)")
        }

        for answer in wrongAnswers {
            let result = evaluator.evaluate(answer: answer, startingCode: "", acceptedAnswers: acceptedAnswers)
            #expect(result.isCorrect == false, "This answer should be wrong: \(answer)")
        }
    }

    @Test("A ? in an accepted answer must be typed, including in optional types")
    func questionMarksAreLiteral() {
        let evaluator = FreeCodingEvaluator()
        let expectations = [
            (pattern: "letvar total:Int = flag ? 1 : 0", answer: "let total = flag ? 1 : 0", isCorrect: true),
            (pattern: "letvar total:Int = flag ? 1 : 0", answer: "let total: Int = flag ?1:0", isCorrect: true),
            (pattern: "letvar total:Int = flag ? 1 : 0", answer: "let total = flag 1 : 0", isCorrect: false),
            (pattern: "letvar name:String? = nil", answer: "var name: String? = nil", isCorrect: true),
            (pattern: "letvar name:String? = nil", answer: "var name: String = nil", isCorrect: false)
        ]

        for expectation in expectations {
            let result = evaluator.evaluate(answer: expectation.answer, startingCode: "", acceptedAnswers: [expectation.pattern])
            #expect(result.isCorrect == expectation.isCorrect, "\(expectation.answer) checked against \(expectation.pattern)")
        }
    }

    @Test("Swift formatting the evaluator normalizes is accepted", arguments: FreeCodingAnswerFixtures.normalizedFormatting)
    func normalizedFormatting(answer: LearnerAnswer) throws {
        #expect(try answer.submit() == .correct, "This answer should be correct:\n\(answer.code)")
    }

    @Test("No shipped question accepts unrelated code", arguments: FreeCodingAnswerFixtures.unrelatedCode)
    func unrelatedCodeIsRejected(code: String) throws {
        for question in try FreeCodingAnswerFixtures.shippedQuestions() {
            let answer = LearnerAnswer(question: question.question, summary: "Unrelated code", code: code)
            #expect(try answer.submit() == .retryableIncorrect, "“\(question.question)” accepted unrelated code.")
        }
    }

    @Test("No shipped question accepts another question's answer")
    func questionsDoNotOverlap() throws {
        let questions = try FreeCodingAnswerFixtures.shippedQuestions()
        let evaluator = FreeCodingEvaluator()

        for question in questions {
            for other in questions where other != question {
                for acceptedAnswer in other.answers {
                    let representativeAnswer = acceptedAnswer
                        .replacing("letvar", with: "var")
                        .replacing("optionalreturn", with: "")
                    let evaluation = evaluator.evaluate(
                        answer: "\(question.startingCode)\n\(representativeAnswer)",
                        startingCode: question.startingCode,
                        acceptedAnswers: question.answers
                    )

                    #expect(
                        evaluation.isCorrect == false,
                        "“\(question.question)” accepted an answer to “\(other.question)”: \(representativeAnswer)"
                    )
                }
            }
        }
    }

    @Test("Every shipped answer pattern is accepted by its own question")
    func shippedPatternsAcceptThemselves() throws {
        let evaluator = FreeCodingEvaluator()

        for question in try FreeCodingAnswerFixtures.shippedQuestions() {
            for acceptedAnswer in question.answers {
                // Write the pattern out the ways a learner could: with either keyword, and with or without return.
                for (keyword, returnKeyword) in [("var", "return"), ("let", "")] {
                    let answer = acceptedAnswer
                        .replacing("letvar", with: keyword)
                        .replacing("optionalreturn", with: returnKeyword)
                    let evaluation = evaluator.evaluate(
                        answer: "\(question.startingCode)\n\(answer)",
                        startingCode: question.startingCode,
                        acceptedAnswers: question.answers
                    )

                    #expect(evaluation.isCorrect, "“\(question.question)” rejected its own answer: \(answer)")
                }
            }
        }
    }

    @Test("Every shipped answer pattern compiles to a regular expression")
    func shippedPatternsCompile() throws {
        let evaluator = FreeCodingEvaluator()

        for question in try FreeCodingAnswerFixtures.shippedQuestions() {
            for acceptedAnswer in question.answers {
                #expect(throws: Never.self, "This pattern is invalid: \(acceptedAnswer)") {
                    try evaluator.expression(from: acceptedAnswer.toAnonymizedVariables())
                }
            }
        }
    }
}
