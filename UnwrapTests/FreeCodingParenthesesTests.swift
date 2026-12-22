//
//  FreeCodingParenthesesTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Free Coding parentheses")
struct FreeCodingParenthesesTests {
    typealias Answer = FreeCodingAnswerFixtures.LearnerAnswer
    typealias Question = FreeCodingAnswerFixtures.Question

    @Test("Parentheses around a whole condition or returned value cannot change a correct answer", arguments: [
        Answer(question: Question.sameIgnoringCase, summary: "Parenthesized condition", code: #"""
            func same(a: String, b: String) -> Bool {
                if (a.lowercased() == b.lowercased()) {
                    return true
                } else {
                    return false
                }
            }
            """#),
        Answer(question: Question.sameIgnoringCase, summary: "Parenthesized return value", code: "func same(a: String, b: String) -> Bool {\n    return (a.lowercased() == b.lowercased())\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "Parenthesized guard condition", code: "func same(a: String, b: String) -> Bool {\n    guard (a.lowercased() == b.lowercased()) else { return false }\n    return true\n}"),
        Answer(question: Question.square, summary: "No space before the parenthesis", code: "func square(n: Int) -> Int {\n    return(n * n)\n}"),
        Answer(question: Question.square, summary: "Doubled parentheses", code: "func square(n: Int) -> Int {\n    return ((n * n))\n}"),
        Answer(question: Question.countFives, summary: "Parenthesized condition without spaces", code: "var count = 0\nfor number in numbers {\n    if(number == 5){\n        count += 1\n    }\n}\nprint(count)"),
        Answer(question: Question.countFives, summary: "Parenthesized where clause", code: "var count = 0\nfor n in numbers where (n == 5) {\n    count += 1\n}\nprint(count)"),
        Answer(question: Question.findTerrys, summary: "Parenthesized condition containing a string", code: #"""
            var terrys = [String]()
            for name in names {
                if (name.hasPrefix("Terry")) {
                    terrys.append(name)
                }
            }
            """#),
        Answer(question: Question.evenNumbers, summary: "Parenthesized condition before a brace on the next line", code: "var evens = [Int]()\nfor i in 1...100 {\n    if (i % 2 == 0)\n    {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.joinStrings, summary: "Parenthesized value containing an array", code: "func join(a: String, b: String) -> String {\n    return ([a, b].joined())\n}"),
        Answer(question: Question.square, summary: "Parenthesized value without return", code: "func square(n: Int) -> Int {\n    (n * n)\n}"),
        Answer(question: Question.countFives, summary: "Parenthesized closure value", code: "print(numbers.filter { ($0 == 5) }.count)")
    ])
    func redundantParentheses(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("Parentheses in the wrong place don't compile, so they are never tidied away", arguments: [
        Answer(question: Question.doubleNumbers, summary: "Closing parenthesis after the closure's brace", code: "let doubled = numbers.map { return ($0 * 2 })"),
        Answer(question: Question.square, summary: "Closing parenthesis after the function's brace", code: "func square(n: Int) -> Int { return (n * n }) "),
        Answer(question: Question.square, summary: "Closing parenthesis on the brace's line", code: "func square(n: Int) -> Int {\n    return (n * n\n})"),
        Answer(question: Question.square, summary: "Semicolon inside the parentheses", code: "func square(n: Int) -> Int {\n    return (n * n;)\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "Parentheses spanning two branches", code: "func same(a: String, b: String) -> Bool {\n    if a.lowercased() == b.lowercased() {\n        return (true\n    } else {\n        return false)\n    }\n}"),
        Answer(question: Question.countFives, summary: "Semicolon inside a condition", code: "var count = 0\nfor number in numbers {\n    if (number == 5;) {\n        count += 1\n    }\n}\nprint(count)"),
        Answer(question: Question.countFives, summary: "Semicolon inside a where clause", code: "var count = 0\nfor number in numbers where (number == 5;) {\n    count += 1\n}\nprint(count)")
    ])
    func misplacedParentheses(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("A range can be wrapped in Range() or in extra parentheses", arguments: [
        Answer(question: Question.evenNumbers, summary: "Range() inside parentheses in a loop", code: "var evens = [Int]()\nfor i in (Range(1...100)) {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "Doubled parentheses in a loop", code: "var evens = [Int]()\nfor i in ((1...100)) {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "Spaces inside the parentheses in a loop", code: "var evens = [Int]()\nfor i in ( 1 ... 100 ) {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "Range() inside parentheses before a method", code: "let evens = (Range(1...100)).filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Doubled parentheses before a method", code: "let evens = ((1...100)).filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Spaces around the operator before a method", code: "let evens = (1 ... 100).filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Method on the next line", code: "let evens = (1...100)\n    .filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Range() inside Array()", code: "let evens = Array(Range(1...100)).filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Doubled parentheses inside Array()", code: "let evens = Array((1...100)).filter { $0 % 2 == 0 }")
    ])
    func wrappedRange(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("A range cannot lose the parentheses it needs, or be wrapped in a way Swift rejects", arguments: [
        Answer(question: Question.evenNumbers, summary: "Method called on a bare range", code: "let evens = 1...100.filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Space in place of the parentheses", code: "let evens = 1...100 .filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Array without its parentheses", code: "let evens = Array 1...100 .filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Range() around a half-open range before a method", code: "let evens = Range(1..<101).filter { $0 % 2 == 0 }"),
        Answer(question: Question.evenNumbers, summary: "Range() around a half-open range in a loop", code: "var evens = [Int]()\nfor i in Range(1..<101) {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}")
    ])
    func unwrappedRange(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("Parentheses around a closure only pass straight after the method it is given to", arguments: [
        Answer(question: Question.countFives, summary: "Around a guard's body", code: "var total = 0\nfor number in numbers {\n    guard number == 5 else ({ continue })\n    total += 1\n}\nprint(total)"),
        Answer(question: Question.product, summary: "Around a function's body", code: "func product(a: Double, b: Double) -> Double ({ a * b })")
    ])
    func misplacedClosureParentheses(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("Only parentheses that wrap the whole condition or value are ignored")
    func meaningfulParentheses() {
        let evaluator = FreeCodingEvaluator()
        let expectations = [
            (pattern: "func pair(a:Int,b:Int) -> (Int, Int){\noptionalreturn (a, b)\n}", answer: "func pair(a: Int, b: Int) -> (Int, Int) {\n    return (a, b)\n}", isCorrect: true),
            // A tuple needs its parentheses.
            (pattern: "func pair(a:Int,b:Int) -> (Int, Int){\noptionalreturn (a, b)\n}", answer: "func pair(a: Int, b: Int) -> (Int, Int) {\n    return a, b\n}", isCorrect: false),
            // These parentheses change which sum is multiplied.
            (pattern: "func scale(a:Int,b:Int) -> Int{\noptionalreturn (a + b) * 2\n}", answer: "func scale(a: Int, b: Int) -> Int {\n    return (a + b) * 2\n}", isCorrect: true),
            (pattern: "func scale(a:Int,b:Int) -> Int{\noptionalreturn (a + b) * 2\n}", answer: "func scale(a: Int, b: Int) -> Int {\n    return a + b * 2\n}", isCorrect: false),
            (pattern: "func scale(a:Int,b:Int) -> Int{\noptionalreturn a + b * 2\n}", answer: "func scale(a: Int, b: Int) -> Int {\n    return (a + b) * 2\n}", isCorrect: false),
            // Each half of a condition can have its own parentheses, which this must leave alone.
            (pattern: "if (a == b) && (c == d){\nprint(a)\n}", answer: "if (a == b) && (c == d) {\n    print(a)\n}", isCorrect: true),
            (pattern: "if (a == b) && (c == d){\nprint(a)\n}", answer: "if a == b) && (c == d {\n    print(a)\n}", isCorrect: false),
            // Unbalanced parentheses don't compile.
            (pattern: "if a == b{\nprint(a)\n}", answer: "if (a == b {\n    print(a)\n}", isCorrect: false),
            (pattern: "if a == b{\nprint(a)\n}", answer: "if a == b) {\n    print(a)\n}", isCorrect: false),
            // A parenthesis inside a string is text, not code.
            (pattern: "if a == \")\"{\nprint(a)\n}", answer: "if (a == \")\") {\n    print(a)\n}", isCorrect: true),
            // An answer bank can be written with the parentheses too.
            (pattern: "if (a == b){\nprint(a)\n}", answer: "if a == b {\n    print(a)\n}", isCorrect: true),
            // Loops and switches take a condition or value the same way.
            (pattern: "while a < b{\nprint(a)\n}", answer: "while (a < b) {\n    print(a)\n}", isCorrect: true),
            (pattern: "switch a{\ndefault:\nprint(a)\n}", answer: "switch (a) {\ndefault:\n    print(a)\n}", isCorrect: true),
            // A value that carries on over the next line isn't wholly inside the parentheses.
            (pattern: "func scale(a:Int,b:Int) -> Int{\noptionalreturn a + b\n* 2\n}", answer: "func scale(a: Int, b: Int) -> Int {\n    return (a + b)\n    * 2\n}", isCorrect: false),
            (pattern: "func scale(a:Int,b:Int) -> Int{\noptionalreturn a + b\n* 2\n}", answer: "func scale(a: Int, b: Int) -> Int {\n    return a + b\n    * 2\n}", isCorrect: true),
            // A binding or pattern can't be parenthesized.
            (pattern: "if let a = b{\nprint(a)\n}", answer: "if (let a = b) {\n    print(a)\n}", isCorrect: false),
            (pattern: "guard let a = b else{\nprint(c)\n}", answer: "guard (let a = b) else {\n    print(c)\n}", isCorrect: false),
            (pattern: "if case .some(let a) = b{\nprint(a)\n}", answer: "if (case .some(let a) = b) {\n    print(a)\n}", isCorrect: false),
            // An answer bank's optional return can have the parentheses as well.
            (pattern: "func square(a:Int) -> Int{\noptionalreturn (a * a)\n}", answer: "func square(a: Int) -> Int {\n    return (a * a)\n}", isCorrect: true),
            (pattern: "func square(a:Int) -> Int{\noptionalreturn (a * a)\n}", answer: "func square(a: Int) -> Int {\n    return a * a\n}", isCorrect: true),
            (pattern: "func square(a:Int) -> Int{\noptionalreturn (a * a)\n}", answer: "func square(a: Int) -> Int {\n    (a * a)\n}", isCorrect: true),
            (pattern: "func square(a:Int) -> Int{\noptionalreturn (a * a)\n}", answer: "func square(a: Int) -> Int {\n    a * a\n}", isCorrect: true),
            // Closure parameters and tuples keep their parentheses.
            (pattern: "let c = d.map{(a) in a}", answer: "let c = d.map { a in a }", isCorrect: false),
            (pattern: "let c = d.map{optionalreturn ($0, $0)}", answer: "let c = d.map { $0, $0 }", isCorrect: false)
        ]

        for expectation in expectations {
            let result = evaluator.evaluate(answer: expectation.answer, startingCode: "", acceptedAnswers: [expectation.pattern])
            #expect(result.isCorrect == expectation.isCorrect, "\(expectation.answer) checked against \(expectation.pattern)")
        }
    }
}
