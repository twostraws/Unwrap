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

    @Test("Swift is case-sensitive, so code in the wrong letter case cannot pass", arguments: [
        Answer(question: Question.sameIgnoringCase, summary: "Lowercase type names", code: "func same(a: string, b: string) -> bool {\n    a.lowercased() == b.lowercased()\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "Capitalized method name", code: "func same(a: String, b: String) -> Bool {\n    a.Lowercased() == b.Lowercased()\n}"),
        Answer(question: Question.joinStrings, summary: "Lowercase return type", code: "func join(a: String, b: String) -> string {\n    a + b\n}"),
        Answer(question: Question.countCharacters, summary: "Capitalized property name", code: "func length(text: String) -> Int {\n    text.Count\n}"),
        Answer(question: Question.square, summary: "Capitalized return", code: "func square(n: Int) -> Int {\n    Return n * n\n}"),
        Answer(question: Question.product, summary: "Lowercase double", code: "func product(a: double, b: double) -> double {\n    a * b\n}"),
        Answer(question: Question.countFives, summary: "Capitalized print", code: "var count = 0\nfor number in numbers {\n    if number == 5 {\n        count += 1\n    }\n}\nPrint(count)"),
        Answer(question: Question.doubleNumbers, summary: "Capitalized map", code: "let doubled = numbers.Map { $0 * 2 }"),
        Answer(question: Question.findTerrys, summary: "Capitalized hasPrefix", code: #"let terrys = names.filter { $0.HasPrefix("Terry") }"#),
        Answer(question: Question.playerScore, summary: "Lowercase property type", code: #"""
            struct Player {
                var score: int {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        Answer(question: Question.playerScore, summary: "Capitalized struct keyword", code: #"""
            Struct Player {
                var score: Int {
                    didSet {
                        print("The score is now \(score)")
                    }
                }
            }
            """#),
        Answer(question: Question.capitalizeWords, summary: "Capitalized uppercased", code: "let capitalized = words.map { $0.Uppercased() }"),
        Answer(question: Question.evenNumbers, summary: "Uppercase if", code: "var evens = [Int]()\nfor i in 1...100 {\n    IF i % 2 == 0 {\n        evens.append(i)\n    }\n}")
    ])
    func wrongLetterCase(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("A function can share its name with its parameter or a value inside it", arguments: [
        Answer(question: Question.square, summary: "Parameter named after the function", code: "func square(square: Int) -> Int {\n    return square * square\n}"),
        Answer(question: Question.square, summary: "Unlabelled parameter named after the function", code: "func square(_ square: Int) -> Int {\n    square * square\n}"),
        Answer(question: Question.square, summary: "Labelled parameter named after the function", code: "func square(of square: Int) -> Int {\n    return square * square\n}"),
        Answer(question: Question.square, summary: "Constant named after the function", code: "func square(number: Int) -> Int {\n    let square = number * number\n    return square\n}"),
        Answer(question: Question.square, summary: "Sample call using the shared name", code: "func square(square: Int) -> Int {\n    return square * square\n}\nprint(square(square: 5))"),
        Answer(question: Question.product, summary: "Second parameter named after the function", code: "func product(a: Double, product: Double) -> Double {\n    return a * product\n}"),
        Answer(question: Question.product, summary: "Variable named after the function", code: "func product(a: Double, b: Double) -> Double {\n    var product = a * b\n    return product\n}"),
        Answer(question: Question.countCharacters, summary: "Parameter and property share the function's name", code: "func count(count: String) -> Int {\n    return count.count\n}"),
        Answer(question: Question.joinStrings, summary: "Constant named after the function", code: "func joined(a: String, b: String) -> String {\n    let joined = a + b\n    return joined\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "First parameter named after the function", code: "func same(same: String, other: String) -> Bool {\n    return same.lowercased() == other.lowercased()\n}")
    ])
    func sharedName(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("Sharing a name cannot hide a wrong answer", arguments: [
        Answer(question: Question.square, summary: "Doubled instead of squared", code: "func square(square: Int) -> Int {\n    return square * 2\n}"),
        Answer(question: Question.square, summary: "Function used as its own value", code: "func square(number: Int) -> Int {\n    return square * square\n}"),
        Answer(question: Question.square, summary: "Constant used before it has a value", code: "func square(number: Int) -> Int {\n    let square = square * square\n    return square\n}"),
        Answer(question: Question.square, summary: "Function calling itself", code: "func square(number: Int) -> Int {\n    return square(number: number)\n}"),
        Answer(question: Question.product, summary: "One parameter multiplied by itself", code: "func product(product: Double, b: Double) -> Double {\n    return product * product\n}")
    ])
    func sharedNameMistake(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("Parameters that aren't Swift are marked wrong like any other mistake", arguments: [
        "func square(n: func m: Int) -> Int {\n    return n * n\n}",
        "func square(a: Int, n: Xfunc m: Int) -> Int {\n    return n * n\n}"
    ])
    func malformedParameters(code: String) throws {
        let answer = Answer(question: Question.square, summary: code, code: code)
        #expect(try answer.submit() == .retryableIncorrect, "\(code)")
    }

    @Test("Printing a value by interpolating it alone into a string prints the same thing", arguments: [
        Answer(question: Question.countFives, summary: "Interpolated total", code: "var count = 0\nfor number in numbers {\n    if number == 5 {\n        count += 1\n    }\n}\nprint(\"\\(count)\")"),
        Answer(question: Question.countFives, summary: "Interpolated expression", code: #"print("\(numbers.filter { $0 == 5 }.count)")"#),
        Answer(question: Question.doubleNumbers, summary: "Interpolated sample output", code: "let doubled = numbers.map { $0 * 2 }\nprint(\"\\(doubled)\")")
    ])
    func printedInterpolation(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("Printing anything more than the value is still a different answer", arguments: [
        #"print("Total: \(count)")"#,
        #"print("\(count) ")"#,
        #"print("\(count)\(count)")"#,
        #"print("count")"#,
        #"print("\\(count)")"#
    ])
    func printedText(call: String) throws {
        let answer = Answer(
            question: Question.countFives,
            summary: call,
            code: "var count = 0\nfor number in numbers {\n    if number == 5 {\n        count += 1\n    }\n}\n\(call)"
        )
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("Equally good solutions are accepted", arguments: [
        Answer(question: Question.sameIgnoringCase, summary: "Lowercasing into constants first", code: #"""
            func same(a: String, b: String) -> Bool {
                let first = a.lowercased()
                let second = b.lowercased()
                return first == second
            }
            """#),
        Answer(question: Question.sameIgnoringCase, summary: "Uppercasing into constants first", code: #"""
            func same(a: String, b: String) -> Bool {
                let first = a.uppercased()
                let second = b.uppercased()
                return second == first
            }
            """#),
        Answer(question: Question.joinStrings, summary: "Appending with +=", code: "func join(a: String, b: String) -> String {\n    var result = a\n    result += b\n    return result\n}"),
        Answer(question: Question.product, summary: "Multiplying in the other order", code: "func product(a: Double, b: Double) -> Double {\n    return b * a\n}"),
        Answer(question: Question.product, summary: "Storing the product multiplied in the other order", code: "func product(a: Double, b: Double) -> Double {\n    let result = b * a\n    return result\n}"),
        Answer(question: Question.doubleNumbers, summary: "Appending an array literal", code: "var doubled = [Int]()\nfor number in numbers {\n    doubled += [number * 2]\n}"),
        Answer(question: Question.doubleNumbers, summary: "Adding a number to itself", code: "var doubled = [Int]()\nfor number in numbers {\n    doubled.append(number + number)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Mapping a number added to itself", code: "let doubled = numbers.map { $0 + $0 }"),
        Answer(question: Question.findTerrys, summary: "A prefix that includes the space after the name", code: #"""
            var terrys = [String]()
            for name in names {
                if name.hasPrefix("Terry ") {
                    terrys.append(name)
                }
            }
            """#),
        Answer(question: Question.findTerrys, summary: "Filtering on a prefix that includes the space", code: #"let terrys = names.filter { $0.hasPrefix("Terry ") }"#),
        Answer(question: Question.playerScore, summary: "Referring to the property through self", code: #"""
            struct Player {
                var score: Int {
                    didSet {
                        print("The score is now \(self.score)")
                    }
                }
            }
            """#)
    ])
    func alternativeSolution(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("Near misses of those solutions are still wrong", arguments: [
        Answer(question: Question.sameIgnoringCase, summary: "Comparing a constant with itself", code: #"""
            func same(a: String, b: String) -> Bool {
                let first = a.lowercased()
                let second = b.lowercased()
                return first == first
            }
            """#),
        Answer(question: Question.sameIgnoringCase, summary: "Lowercasing only one string", code: #"""
            func same(a: String, b: String) -> Bool {
                let first = a.lowercased()
                let second = b
                return first == second
            }
            """#),
        Answer(question: Question.joinStrings, summary: "Appending the first string to itself", code: "func join(a: String, b: String) -> String {\n    var result = a\n    result += a\n    return result\n}"),
        Answer(question: Question.joinStrings, summary: "Appending in the wrong order", code: "func join(a: String, b: String) -> String {\n    var result = b\n    result += a\n    return result\n}"),
        Answer(question: Question.product, summary: "Squaring the second number", code: "func product(a: Double, b: Double) -> Double {\n    return b * b\n}"),
        Answer(question: Question.doubleNumbers, summary: "Appending the number unchanged", code: "var doubled = [Int]()\nfor number in numbers {\n    doubled += [number]\n}"),
        Answer(question: Question.doubleNumbers, summary: "Adding one instead of doubling", code: "var doubled = [Int]()\nfor number in numbers {\n    doubled.append(number + 1)\n}"),
        Answer(question: Question.findTerrys, summary: "A prefix with two spaces", code: #"let terrys = names.filter { $0.hasPrefix("Terry  ") }"#),
        Answer(question: Question.findTerrys, summary: "A suffix that includes the space", code: #"let terrys = names.filter { $0.hasSuffix(" Terry") }"#),
        Answer(question: Question.playerScore, summary: "Printing the old value through self", code: #"""
            struct Player {
                var score: Int {
                    didSet {
                        print("The score is now \(self.oldValue)")
                    }
                }
            }
            """#)
    ])
    func nearMiss(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }
}
