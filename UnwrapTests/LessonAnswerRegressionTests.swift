//
//  LessonAnswerRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Lesson answer keys")
struct LessonAnswerRegressionTests {
    @Test(
        "Answering true earns credit for valid Swift and the guard example that prints",
        arguments: [
            ("Accepting parameters in a closure", "let calculateResult = { (answer) in"),
            ("Access control", "let drJones = Doctor("),
            ("Returning values", "func giveDog(food: String) -> String"),
            ("Returning values from a closure", "let shovelSnow = { (depth) -> String in"),
            ("Returning values from a closure", "let goSurfing = { (waveHeight: Int) in"),
            ("Unwrapping with guard", #"plantTree("willow")"#)
        ]
    )
    func acceptsTrue(title: String, snippet: String) throws {
        let review = try Lesson(title: title).review

        // Isolate the shipped example so a random selection can't skip it.
        let example = ReviewContent(
            title: review.title,
            postscript: review.postscript,
            kind: review.kind,
            question: review.question,
            hint: review.hint,
            correct: review.correct.filter { $0.text.contains(snippet) },
            wrong: review.wrong.filter { $0.text.contains(snippet) },
            syntaxHighlighting: review.syntaxHighlighting
        )
        var session = ReviewSession(content: example, random: ScriptedRandomSource([]))
        try #require(session.candidates.count == 1)

        session.answerCurrent(true)

        #expect(session.submittedAnswerWasCorrect == true)
    }
}
