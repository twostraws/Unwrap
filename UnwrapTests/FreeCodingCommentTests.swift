//
//  FreeCodingCommentTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

/// Comments must not stop a correct Free Coding answer being accepted, and commented-out code must not count.
@Suite("Free Coding comments", .serialized)
struct FreeCodingCommentTests {
    typealias LearnerAnswer = FreeCodingAnswerFixtures.LearnerAnswer
    typealias Question = FreeCodingAnswerFixtures.Question

    // Swift Testing evaluates parameterized arguments outside the main actor
    // while registering tests, so these fixture values must be nonisolated.
    nonisolated struct CommentRemoval: CustomTestStringConvertible {
        let summary: String
        let code: String
        let expectedOutput: String

        var testDescription: String { summary }

        init(_ summary: String, code: String, expectedOutput: String) {
            self.summary = summary
            self.code = code
            self.expectedOutput = expectedOutput
        }

        init(_ summary: String, unchanged code: String) {
            self.init(summary, code: code, expectedOutput: code)
        }
    }

    private nonisolated enum Fixtures {
        static let removals = [
            CommentRemoval("A comment at the end of a line", code: "let a = 1 // one", expectedOutput: "let a = 1  "),
            CommentRemoval("A comment on its own line", code: "// Setup\nlet a = 1", expectedOutput: " \nlet a = 1"),
            CommentRemoval("An empty comment at the very end", code: "let a = 1 //", expectedOutput: "let a = 1  "),
            CommentRemoval("Several line comments", code: "// one\nlet a = 1 // two\n// three", expectedOutput: " \nlet a = 1  \n "),
            CommentRemoval("A block comment in the middle of a line", code: "let a /* one */ = 1", expectedOutput: "let a   = 1"),
            CommentRemoval("A block comment that is the only space between words", code: "let/* one */a = 1", expectedOutput: "let a = 1"),
            CommentRemoval("A block comment touching operators", code: "n+/* one */+m", expectedOutput: "n+ +m"),
            CommentRemoval("A line comment touching an operator", code: "let n =// one\n1", expectedOutput: "let n = \n1"),
            CommentRemoval("A block comment over several lines", code: "let a = 1\n/* one\ntwo */\nlet b = 2", expectedOutput: "let a = 1\n \nlet b = 2"),
            CommentRemoval("Nested block comments", code: "a /* outer /* inner */ still outer */ b", expectedOutput: "a   b"),
            CommentRemoval("A block comment that is never closed", code: "let a = 1 /* never closed", expectedOutput: "let a = 1  "),
            CommentRemoval("Documentation comments", code: "/// Docs\nvar a = 1\n/** More */ var b = 2", expectedOutput: " \nvar a = 1\n  var b = 2"),
            CommentRemoval("A comment inside string interpolation", code: #"print("\(a /* one */)")"#, expectedOutput: #"print("\(a  )")"#),
            CommentRemoval("A string followed by a comment", code: #"let site = "https://example.com" // home"#, expectedOutput: #"let site = "https://example.com"  "#),
            CommentRemoval("// inside a string", unchanged: #"print("https://example.com")"#),
            CommentRemoval("/* */ inside a string", unchanged: #"print("/* not a comment */")"#),
            CommentRemoval("// inside a multi-line string", unchanged: "let text = \"\"\"\nhttps://example.com\n\"\"\""),
            CommentRemoval("// inside a string inside interpolation", unchanged: #"print("\("a//b")")"#),
            CommentRemoval("Division", unchanged: "let half = total / 2\nhalf /= 2"),
            CommentRemoval("Code without comments", unchanged: "for i in 1...10 {\n    print(i)\n}"),
            CommentRemoval("No code at all", unchanged: "")
        ]

        static let acceptedAnswers = [
            LearnerAnswer(question: Question.evenNumbers, summary: "A comment inside a loop", code: #"""
                var evens = [Int]()
                for i in 1...100 {
                    // Only keep even numbers.
                    if i % 2 == 0 {
                        evens.append(i)
                    }
                }
                """#),
            LearnerAnswer(question: Question.countFives, summary: "A comment at the end of a line", code: #"""
                var count = 0
                for number in numbers {
                    if number == 5 {
                        count += 1 // Found another five.
                    }
                }
                print(count)
                """#),
            LearnerAnswer(question: Question.sameIgnoringCase, summary: "A comment inside a function", code: #"""
                func isSame(a: String, b: String) -> Bool {
                    // Lowercase both, so letter case doesn't matter.
                    a.lowercased() == b.lowercased()
                }
                """#),
            LearnerAnswer(question: Question.joinStrings, summary: "A comment after an opening brace", code: #"""
                func join(a: String, b: String) -> String { // Glue them together.
                    a + b
                }
                """#),
            LearnerAnswer(question: Question.doubleNumbers, summary: "A block comment inside a closure", code: "let doubled = numbers.map { /* double it */ $0 * 2 }"),
            LearnerAnswer(question: Question.findTerrys, summary: "A comment containing quotes and braces", code: #"""
                var terrys = [String]()
                for name in names {
                    // Keep names like "Terry {surname}".
                    if name.hasPrefix("Terry") {
                        terrys.append(name)
                    }
                }
                """#),
            LearnerAnswer(question: Question.playerScore, summary: "Documentation and line comments in a struct", code: #"""
                /// A player in the game.
                struct Player {
                    /// The player's current score.
                    var score: Int {
                        didSet {
                            // Announce every change.
                            print("The score is now \(score)")
                        }
                    }
                }
                """#),
            LearnerAnswer(question: Question.capitalizeWords, summary: "A wrong attempt commented out above the answer", code: #"""
                // let capitalized = words.map { $0.lowercased() }
                let capitalized = words.map { $0.uppercased() }
                """#),
            LearnerAnswer(question: Question.evenNumbers, summary: "A multi-line block comment above the answer", code: #"""
                /*
                 Filter the range, keeping
                 only the even numbers.
                 */
                let evens = (1...100).filter { $0 % 2 == 0 }
                """#)
        ]

        static let rejectedAnswers = [
            LearnerAnswer(question: Question.evenNumbers, summary: "A correct answer commented out with //", code: "// let evens = (1...100).filter { $0 % 2 == 0 }"),
            LearnerAnswer(question: Question.evenNumbers, summary: "A correct answer commented out with /* */", code: "/* let evens = (1...100).filter { $0 % 2 == 0 } */"),
            LearnerAnswer(question: Question.evenNumbers, summary: "A correct answer inside a documentation comment", code: "/// let evens = (1...100).filter { $0 % 2 == 0 }"),
            LearnerAnswer(question: Question.countFives, summary: "The print() commented out", code: #"""
                var count = 0
                for number in numbers {
                    if number == 5 {
                        count += 1
                    }
                }
                // print(count)
                """#),
            LearnerAnswer(question: Question.capitalizeWords, summary: "The correct line commented out, leaving a wrong one", code: #"""
                // let capitalized = words.map { $0.uppercased() }
                let capitalized = words.map { $0.lowercased() }
                """#),
            LearnerAnswer(question: Question.playerScore, summary: "The property observer commented out", code: #"""
                struct Player {
                    var score: Int /* {
                        didSet {
                            print("The score is now \(score)")
                        }
                    } */
                }
                """#)
        ]
    }

    @Test("Comments are removed from code, and strings are left alone", arguments: Fixtures.removals)
    func commentRemoval(removal: CommentRemoval) {
        #expect(FreeCodingEvaluator().removingComments(from: removal.code) == removal.expectedOutput)
    }

    @Test("Comments don't stop a correct answer being accepted", arguments: Fixtures.acceptedAnswers)
    func commentedAnswerIsAccepted(answer: LearnerAnswer) throws {
        #expect(try answer.submit() == .correct, "This answer should be correct:\n\(answer.code)")
    }

    @Test("Commented-out code doesn't count towards an answer", arguments: Fixtures.rejectedAnswers)
    func commentedOutCodeIsRejected(answer: LearnerAnswer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "This answer should be wrong:\n\(answer.code)")
    }

    @Test("Comment markers inside strings are checked as written")
    func commentMarkersInStrings() {
        let evaluator = FreeCodingEvaluator()
        let acceptedAnswers = [#"print("https://example.com")"#]

        for answer in [#"print("https://example.com")"#, #"print("https://example.com") // Visit the site."#] {
            let result = evaluator.evaluate(answer: answer, startingCode: "", acceptedAnswers: acceptedAnswers)
            #expect(result.isCorrect, "This answer should be correct: \(answer)")
        }

        let truncated = evaluator.evaluate(answer: #"print("https:")"#, startingCode: "", acceptedAnswers: acceptedAnswers)
        #expect(truncated.isCorrect == false)
    }

    @Test("A comment added after the starting code is ignored")
    func commentAfterStartingCode() {
        var state = FreeCodingQuestionState(
            content: FreeCodingContent(
                question: "Print the language.",
                hint: "Use print().",
                startingCode: "let language = \"Swift\"",
                answers: ["print(language)"]
            )
        )

        state.updateEditor(
            FreeCodingEditorState(source: "let language = \"Swift\" // Given.\nprint(language) // Show it.", colorScheme: .light)
        )

        #expect(state.check() == .correct)
    }
}
