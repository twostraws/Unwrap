//
//  FreeCodingAnswerFixtures.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

// Swift Testing evaluates parameterized arguments outside the main actor
// while registering tests, so these fixture values must be nonisolated.

/// Answers a learner might type into the Free Coding questions that ship in the app.
nonisolated enum FreeCodingAnswerFixtures {
    struct LearnerAnswer: CustomTestStringConvertible {
        /// A phrase that appears in exactly one shipped question's prompt.
        let question: String
        let summary: String
        let code: String

        var testDescription: String { summary }
    }

    /// Phrases that identify each shipped question without depending on its position in the file.
    enum Question {
        static let sameIgnoringCase = "regardless of what letter case"
        static let joinStrings = "returns them joined together"
        static let countCharacters = "how many characters are in the string"
        static let square = "returns that number squared"
        static let product = "two Doubles and returns their product"
        static let countFives = "contains the number 5"
        static let doubleNumbers = "doubles all the numbers"
        static let findTerrys = "first name Terry"
        static let playerScore = "`Player` struct"
        static let capitalizeWords = "all the items in `words`, capitalized"
        static let evenNumbers = "all even numbers"
    }
}

nonisolated extension FreeCodingAnswerFixtures {
    static let accepted = [
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "Lowercased comparison with an implicit return", code: #"""
            func isSame(_ a: String, _ b: String) -> Bool {
                a.lowercased() == b.lowercased()
            }
            """#),
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "Uppercased comparison on one line with argument labels", code: "func compare(_ first: String, with second: String) -> Bool { first.uppercased() == second.uppercased() }"),
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "Comparing with caseInsensitiveCompare()", code: "func isSame(a: String, b: String) -> Bool {\n    a.caseInsensitiveCompare(b) == .orderedSame\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Joining with +", code: #"""
            func join(_ first: String, _ second: String) -> String {
                first + second
            }
            """#),
        LearnerAnswer(question: Question.joinStrings, summary: "Joining an array literal with joined()", code: "func join(a: String, b: String) -> String {\n    [a, b].joined()\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Returning an array literal joined with joined()", code: "func join(a: String, b: String) -> String {\n    return [a, b].joined()\n}"),
        LearnerAnswer(question: Question.countCharacters, summary: "Reading count", code: #"""
            func length(text: String) -> Int {
                text.count
            }
            """#),
        LearnerAnswer(question: Question.square, summary: "Multiplying a number by itself", code: #"""
            func square(_ number: Int) -> Int {
                number * number
            }
            """#),
        LearnerAnswer(question: Question.product, summary: "Multiplying two Doubles", code: #"""
            func product(_ a: Double, _ b: Double) -> Double {
                a * b
            }
            """#),
        LearnerAnswer(question: Question.countFives, summary: "Counting fives in a loop", code: #"""
            var count = 0
            for number in numbers {
                if number == 5 {
                    count += 1
                }
            }
            print(count)
            """#),
        LearnerAnswer(question: Question.countFives, summary: "Counting fives with an explicitly typed counter", code: #"""
            var count: Int = 0
            for number in numbers {
                if number == 5 {
                    count += 1
                }
            }
            print(count)
            """#),
        LearnerAnswer(question: Question.countFives, summary: "Counting fives with tab indentation", code: "var count = 0\nfor number in numbers {\n\tif number == 5 {\n\t\tcount += 1\n\t}\n}\nprint(count)"),
        LearnerAnswer(question: Question.countFives, summary: "Counting fives with filter inside print()", code: "print(numbers.filter { $0 == 5 }.count)"),
        LearnerAnswer(question: Question.countFives, summary: "Filtering the fives, then printing the count", code: "let fives = numbers.filter { $0 == 5 }\nprint(fives.count)"),
        LearnerAnswer(question: Question.countFives, summary: "Counting fives with reduce()", code: "let total = numbers.reduce(0) { $0 + ($1 == 5 ? 1 : 0) }\nprint(total)"),
        LearnerAnswer(question: Question.countFives, summary: "Counting fives with reduce() inside print()", code: "print(numbers.reduce(0) { $0 + ($1 == 5 ? 1 : 0) })"),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Doubling with map and $0", code: "let doubled = numbers.map { $0 * 2 }"),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Doubling with 2 on the left", code: "let doubled = numbers.map { 2 * $0 }"),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Doubling with a named closure parameter", code: "let doubled = numbers.map { number in number * 2 }"),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Doubling with the closure inside parentheses", code: "let doubled = numbers.map({ $0 * 2 })"),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Doubling in a loop", code: #"""
            var doubled = [Int]()
            for number in numbers {
                doubled.append(number * 2)
            }
            """#),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Doubling in a loop with Array<Int>", code: #"""
            var doubled = Array<Int>()
            for number in numbers {
                doubled.append(number * 2)
            }
            """#),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Doubling in a loop with an explicit array type", code: #"""
            var doubled: [Int] = [Int]()
            for number in numbers {
                doubled.append(number * 2)
            }
            """#),
        LearnerAnswer(question: Question.findTerrys, summary: "Filtering with hasPrefix()", code: #"let terrys = names.filter { $0.hasPrefix("Terry") }"#),
        LearnerAnswer(question: Question.findTerrys, summary: "Filtering with hasPrefix() and smart quotes", code: "let terrys = names.filter { $0.hasPrefix(\u{201C}Terry\u{201D}) }"),
        LearnerAnswer(question: Question.findTerrys, summary: "Filtering on the first word using first", code: #"let terrys = names.filter { $0.split(separator: " ").first == "Terry" }"#),
        LearnerAnswer(question: Question.findTerrys, summary: "Filtering on the first word using [0]", code: #"let terrys = names.filter { $0.split(separator: " ")[0] == "Terry" }"#),
        LearnerAnswer(question: Question.findTerrys, summary: "Collecting Terrys in a loop", code: #"""
            var terrys = [String]()
            for name in names {
                if name.hasPrefix("Terry") {
                    terrys.append(name)
                }
            }
            """#),
        LearnerAnswer(question: Question.playerScore, summary: "didSet with no default score", code: #"""
            struct Player {
                var score: Int {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        LearnerAnswer(question: Question.playerScore, summary: "didSet with an inferred default score", code: #"""
            struct Player {
                var score = 0 {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        LearnerAnswer(question: Question.playerScore, summary: "didSet with a typed default score", code: #"""
            struct Player {
                var score: Int = 0 {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        LearnerAnswer(question: Question.capitalizeWords, summary: "Uppercasing with map", code: "let capitalized = words.map { $0.uppercased() }"),
        LearnerAnswer(question: Question.capitalizeWords, summary: "Uppercasing in a loop", code: #"""
            var capitalized = [String]()
            for word in words {
                capitalized.append(word.uppercased())
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "Filtering a range with %", code: "let evens = (1...100).filter { $0 % 2 == 0 }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Filtering a range with isMultiple(of:)", code: "let evens = (1...100).filter { $0.isMultiple(of: 2) }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Filtering a range with the closure inside parentheses", code: "let evens = (1...100).filter({ $0 % 2 == 0 })"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Filtering a half-open range", code: "let evens = (1..<101).filter { $0 % 2 == 0 }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Filtering Array(1...100)", code: "let evens = Array(1...100).filter { $0 % 2 == 0 }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Making an array from stride()", code: "let evens = Array(stride(from: 2, through: 100, by: 2))"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Appending evens in a loop", code: #"""
            var evens = [Int]()
            for i in 1...100 {
                if i % 2 == 0 {
                    evens.append(i)
                }
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "Looping over Range(1...100)", code: #"""
            var evens = [Int]()
            for i in Range(1...100) {
                if i % 2 == 0 {
                    evens.append(i)
                }
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "Looping with an auto-substituted ellipsis", code: #"""
            var evens = [Int]()
            for i in 1…100 {
                if i % 2 == 0 {
                    evens.append(i)
                }
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "Looping with stride()", code: #"""
            var evens = [Int]()
            for i in stride(from: 2, through: 100, by: 2) {
                evens.append(i)
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "Skipping odd numbers with guard", code: #"""
            var evens = [Int]()
            for i in 1...100 {
                guard i % 2 == 0 else {
                    continue
                }
                evens.append(i)
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "Opening braces on their own lines", code: #"""
            var evens = [Int]()
            for i in 1...100
            {
                if i % 2 == 0
                {
                    evens.append(i)
                }
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "Every statement on one line with semicolons", code: "var evens = [Int](); for i in 1...100 { if i % 2 == 0 { evens.append(i) } }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "A comment before the code", code: #"""
            // Collect the even numbers.
            var evens = [Int]()
            for i in 1...100 {
                if i % 2 == 0 {
                    evens.append(i)
                }
            }
            """#)
    ]
}

nonisolated extension FreeCodingAnswerFixtures {
    static let rejected = [
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "A case-sensitive comparison", code: "func isSame(a: String, b: String) -> Bool {\n    a == b\n}"),
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "Comparing a string with itself", code: "func isSame(a: String, b: String) -> Bool {\n    a.lowercased() == a.lowercased()\n}"),
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "Returning a String instead of a Bool", code: "func isSame(a: String, b: String) -> String {\n    a.lowercased() == b.lowercased()\n}"),
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "Checking caseInsensitiveCompare() for the wrong result", code: "func isSame(a: String, b: String) -> Bool {\n    a.caseInsensitiveCompare(b) == .orderedAscending\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Joining in the wrong order", code: "func join(a: String, b: String) -> String {\n    b + a\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Joining the first string to itself", code: "func join(a: String, b: String) -> String {\n    a + a\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Joining with a space between", code: "func join(a: String, b: String) -> String {\n    a + \" \" + b\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Joining an array literal in the wrong order", code: "func join(a: String, b: String) -> String {\n    [b, a].joined()\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Joining an array literal with a space separator", code: "func join(a: String, b: String) -> String {\n    [a, b].joined(separator: \" \")\n}"),
        LearnerAnswer(question: Question.countCharacters, summary: "Returning the string itself", code: "func length(text: String) -> String {\n    text\n}"),
        LearnerAnswer(question: Question.countCharacters, summary: "An off-by-one count", code: "func length(text: String) -> Int {\n    text.count + 1\n}"),
        LearnerAnswer(question: Question.square, summary: "Doubling instead of squaring", code: "func square(number: Int) -> Int {\n    number * 2\n}"),
        LearnerAnswer(question: Question.square, summary: "Adding instead of multiplying", code: "func square(number: Int) -> Int {\n    number + number\n}"),
        LearnerAnswer(question: Question.product, summary: "Adding instead of multiplying", code: "func multiply(a: Double, b: Double) -> Double {\n    a + b\n}"),
        LearnerAnswer(question: Question.product, summary: "Using Int rather than Double", code: "func multiply(a: Int, b: Int) -> Int {\n    a * b\n}"),
        LearnerAnswer(question: Question.countFives, summary: "Counting but never printing", code: #"""
            var count = 0
            for number in numbers {
                if number == 5 {
                    count += 1
                }
            }
            """#),
        LearnerAnswer(question: Question.countFives, summary: "Counting the wrong number", code: #"""
            var count = 0
            for number in numbers {
                if number == 3 {
                    count += 1
                }
            }
            print(count)
            """#),
        LearnerAnswer(question: Question.countFives, summary: "Setting the counter instead of adding to it", code: #"""
            var count = 0
            for number in numbers {
                if number == 5 {
                    count = 1
                }
            }
            print(count)
            """#),
        LearnerAnswer(question: Question.countFives, summary: "Printing a running count inside the loop", code: #"""
            var count = 0
            for number in numbers {
                if number == 5 {
                    count += 1
                    print(count)
                }
            }
            """#),
        LearnerAnswer(question: Question.countFives, summary: "Counting the wrong number with reduce()", code: "let total = numbers.reduce(0) { $0 + ($1 == 3 ? 1 : 0) }\nprint(total)"),
        LearnerAnswer(question: Question.countFives, summary: "Counting everything except fives with reduce()", code: "let total = numbers.reduce(0) { $0 + ($1 == 5 ? 0 : 1) }\nprint(total)"),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Adding one instead of doubling", code: "let doubled = numbers.map { $0 + 1 }"),
        LearnerAnswer(question: Question.doubleNumbers, summary: "Squaring instead of doubling", code: "let doubled = numbers.map { $0 * $0 }"),
        LearnerAnswer(question: Question.findTerrys, summary: "Using contains(), which also finds the surname Terry", code: #"let terrys = names.filter { $0.contains("Terry") }"#),
        LearnerAnswer(question: Question.findTerrys, summary: "Finding Terry as a surname", code: #"let terrys = names.filter { $0.hasSuffix("Terry") }"#),
        LearnerAnswer(question: Question.playerScore, summary: "Printing in willSet, before the score changes", code: #"""
            struct Player {
                var score: Int {
                    willSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        LearnerAnswer(question: Question.playerScore, summary: "A class rather than a struct", code: #"""
            class Player {
                var score: Int = 0 {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        LearnerAnswer(question: Question.playerScore, summary: "No property observer", code: "struct Player {\n    var score: Int\n}"),
        LearnerAnswer(question: Question.playerScore, summary: "A String score", code: #"""
            struct Player {
                var score: String {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        LearnerAnswer(question: Question.capitalizeWords, summary: "Using capitalized, which gives title case", code: "let capitalized = words.map { $0.capitalized }"),
        LearnerAnswer(question: Question.capitalizeWords, summary: "Lowercasing instead of uppercasing", code: "let capitalized = words.map { $0.lowercased() }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Keeping odd numbers", code: "let evens = (1...100).filter { $0 % 2 == 1 }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Leaving out 100", code: "let evens = (1..<100).filter { $0 % 2 == 0 }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Starting from 0", code: "let evens = (0...100).filter { $0 % 2 == 0 }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Keeping multiples of 3", code: "let evens = (1...100).filter { $0 % 3 == 0 }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Striding from 0", code: "let evens = Array(stride(from: 0, through: 100, by: 2))"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Striding up to but not including 100", code: "let evens = Array(stride(from: 2, to: 100, by: 2))")
    ]

    /// Answers with return written out, where the bundled answers mark return as optional with `optionalreturn`.
    static let explicitReturn = [
        LearnerAnswer(question: Question.sameIgnoringCase, summary: "Returning a case-insensitive comparison", code: "func isSame(a: String, b: String) -> Bool {\n    return a.lowercased() == b.lowercased()\n}"),
        LearnerAnswer(question: Question.joinStrings, summary: "Returning two joined strings", code: "func join(a: String, b: String) -> String {\n    return a + b\n}"),
        LearnerAnswer(question: Question.countCharacters, summary: "Returning count", code: "func length(text: String) -> Int {\n    return text.count\n}"),
        LearnerAnswer(question: Question.square, summary: "Returning a squared number", code: "func square(number: Int) -> Int {\n    return number * number\n}"),
        LearnerAnswer(question: Question.product, summary: "Returning a product", code: "func multiply(a: Double, b: Double) -> Double {\n    return a * b\n}"),
        LearnerAnswer(question: Question.capitalizeWords, summary: "Returning from a map closure", code: "let capitalized = words.map { return $0.uppercased() }"),
        LearnerAnswer(question: Question.evenNumbers, summary: "Returning from a filter closure", code: "let evens = (1...100).filter { return $0 % 2 == 0 }")
    ]

    /// Formatting that Swift allows and the evaluator normalizes before matching.
    static let normalizedFormatting = [
        LearnerAnswer(question: Question.capitalizeWords, summary: "An empty array literal with a space after the type colon", code: #"""
            var capitalized: [String] = []
            for word in words {
                capitalized.append(word.uppercased())
            }
            """#),
        LearnerAnswer(question: Question.evenNumbers, summary: "An auto-substituted ellipsis inside parentheses", code: "let evens = (1…100).filter { $0 % 2 == 0 }"),
        LearnerAnswer(question: Question.countFives, summary: "A variable declared without spaces around =", code: #"""
            var count=0
            for number in numbers {
                if number == 5 {
                    count += 1
                }
            }
            print(count)
            """#)
    ]

    /// Code that compiles but solves none of the questions.
    static let unrelatedCode = [
        #"print("Hello, world!")"#,
        "var score = 0",
        "struct Player {\n}",
        "func greet(name: String) -> String {\n    \"Hello, \\(name)\"\n}",
        "   \n\t  "
    ]
}

@MainActor
extension FreeCodingAnswerFixtures {
    static func shippedQuestions() throws -> [FreeCodingContent] {
        try Bundle.main.decode([FreeCodingContent].self, from: "FreeCoding.json")
    }
}

@MainActor
extension FreeCodingAnswerFixtures.LearnerAnswer {
    /// Types this answer beneath the question's starting code, as a learner does in Practice, then submits it.
    func submit() throws -> PracticeAnswerResult? {
        let matches = try FreeCodingAnswerFixtures.shippedQuestions().filter { $0.question.contains(question) }
        try #require(matches.count == 1, "Expected exactly one Free Coding question containing “\(question)”.")

        var state = FreeCodingQuestionState(content: matches[0])
        state.updateEditor(FreeCodingEditorState(source: state.editor.source + code, colorScheme: .light))
        return state.check()
    }
}
