//
//  FreeCodingBracketSpacingTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Free Coding spaces inside brackets")
struct FreeCodingBracketSpacingTests {
    typealias Answer = FreeCodingAnswerFixtures.LearnerAnswer
    typealias Question = FreeCodingAnswerFixtures.Question

    @Test("Spaces just inside parentheses and square brackets cannot change a correct answer", arguments: [
        Answer(question: Question.countFives, summary: "Inside a call's parentheses", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint( total )"),
        Answer(question: Question.countFives, summary: "After an opening parenthesis only", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint( total)"),
        Answer(question: Question.countFives, summary: "Before a closing parenthesis only", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint(total )"),
        Answer(question: Question.countFives, summary: "Tabs inside a call's parentheses", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint(\ttotal\t)"),
        Answer(question: Question.countFives, summary: "Inside parentheses that group a value", code: "let total = numbers.reduce( 0 ) { $0 + ( $1 == 5 ? 1 : 0 ) }\nprint( total )"),
        Answer(question: Question.countFives, summary: "Inside a condition's parentheses", code: "var total = 0\nfor number in numbers {\n    if ( number == 5 ) {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "A comment inside a call's parentheses", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint(/* how many */ total)"),
        Answer(question: Question.square, summary: "Inside a parameter list", code: "func square( n: Int ) -> Int {\n    return n * n\n}"),
        Answer(question: Question.square, summary: "Inside a returned value's parentheses", code: "func square(n: Int) -> Int {\n    return ( n * n )\n}"),
        Answer(question: Question.product, summary: "Inside a sample call", code: "func product(a: Double, b: Double) -> Double {\n    return a * b\n}\nprint( product( a: 1.5, b: 2 ) )"),
        Answer(question: Question.joinStrings, summary: "Inside an interpolation", code: #"func join(a: String, b: String) -> String {\#n    return "\( a )\( b )"\#n}"#),
        Answer(question: Question.joinStrings, summary: "Inside an array", code: "func join(a: String, b: String) -> String {\n    return [ a, b ].joined()\n}"),
        Answer(question: Question.doubleNumbers, summary: "Inside an array's type and a subscript", code: "var doubled = [ Int ]()\nfor i in 0..<numbers.count {\n    doubled.append( numbers[ i ] * 2 )\n}"),
        Answer(question: Question.doubleNumbers, summary: "Tabs inside square brackets", code: "var doubled = [\tInt\t]()\nfor i in 0..<numbers.count {\n    doubled.append(numbers[\ti\t] * 2)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Several spaces at once", code: "var doubled = [   Int   ]()\nfor i in 0..<numbers.count {\n    doubled.append(   numbers[  i  ] * 2   )\n}"),
        Answer(question: Question.doubleNumbers, summary: "Inside empty parentheses", code: "var doubled = [Int]( )\nfor number in numbers {\n    doubled.append(number * 2)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Inside an empty array with a type annotation", code: "var doubled: [ Int ] = [ ]\nfor number in numbers {\n    doubled.append(number * 2)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Around a closure in parentheses", code: "let doubled = numbers.map( { $0 * 2 } )"),
        Answer(question: Question.evenNumbers, summary: "Around a range and a method's argument", code: "let evens = ( 1...100 ).filter { $0.isMultiple( of: 2 ) }"),
        Answer(question: Question.findTerrys, summary: "Around a string", code: #"let terrys = names.filter { $0.hasPrefix( "Terry" ) }"#),
        Answer(question: Question.findTerrys, summary: "Around a labelled argument and a subscript", code: #"let terrys = names.filter { $0.split( separator: " " )[ 0 ] == "Terry" }"#),
        Answer(question: Question.playerScore, summary: "Around a string with an interpolation", code: #"struct Player {\#n    var score: Int {\#n        didSet {\#n            print( "The score is now \( score )" )\#n        }\#n    }\#n}"#)
    ])
    func spacesInsideBrackets(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    @Test("Spaces inside brackets cannot hide a mistake", arguments: [
        Answer(question: Question.countFives, summary: "Missing closing parenthesis", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint( total"),
        Answer(question: Question.countFives, summary: "Semicolon inside a call's parentheses", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint( total; )"),
        Answer(question: Question.countFives, summary: "Square brackets in place of parentheses", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint[ total ]"),
        Answer(question: Question.countFives, summary: "Operator joined to an opening parenthesis", code: "let total = numbers.reduce( 0 ) { $0 +( $1 == 5 ? 1 : 0 ) }\nprint( total )"),
        Answer(question: Question.sameIgnoringCase, summary: "Space between ! and an opening parenthesis", code: "func same(a: String, b: String) -> Bool {\n    return ! ( a.lowercased() != b.lowercased() )\n}"),
        Answer(question: Question.doubleNumbers, summary: "Operator joined to a closing bracket", code: "var doubled = [ Int ]()\nfor i in 0..<numbers.count {\n    doubled.append( numbers[ i ]* 2 )\n}"),
        Answer(question: Question.doubleNumbers, summary: "Minus joined to a number inside parentheses", code: "var doubled = [Int]()\nfor i in 0...( numbers.count -1 ) {\n    doubled.append(numbers[i] * 2)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Closure's parentheses on the next line", code: "let doubled = numbers.map\n( { $0 * 2 } )")
    ])
    func mistakesInsideBrackets(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("Spaces inside brackets only matter when the brackets are text in a string or a regular expression")
    func bracketsInLiterals() {
        let evaluator = FreeCodingEvaluator()
        let expectations = [
            (pattern: #"print("(done)")"#, answer: #"print( "(done)" )"#, isCorrect: true),
            (pattern: #"print("(done)")"#, answer: #"print("( done )")"#, isCorrect: false),
            (pattern: #"print("( done )")"#, answer: #"print( "( done )" )"#, isCorrect: true),
            (pattern: #"print("( done )")"#, answer: #"print("(done)")"#, isCorrect: false),
            (pattern: #"let a = "[1, 2]""#, answer: #"let a = "[ 1, 2 ]""#, isCorrect: false),
            (pattern: #"let a = "[ 1, 2 ]""#, answer: #"let a = "[1, 2]""#, isCorrect: false),
            // An interpolation is code, but the text around it isn't.
            (pattern: #"print("Total (\(a))")"#, answer: #"print("Total (\( a ))")"#, isCorrect: true),
            (pattern: #"print("Total (\(a))")"#, answer: #"print("Total ( \(a) )")"#, isCorrect: false),
            // A regular expression is text too: [ a] matches a space and [a] doesn't.
            (pattern: "let r = #/[a]+/#", answer: "let r = #/[a]+/#", isCorrect: true),
            (pattern: "let r = #/[a]+/#", answer: "let r = #/[ a]+/#", isCorrect: false),
            (pattern: "let r = /(a)/", answer: "let r = /( a )/", isCorrect: false),
            (pattern: "let r = #/a b/#", answer: "let r = #/a  b/#", isCorrect: false),
            // A division is code, so its spaces are still a matter of style.
            (pattern: "let c = (a / 2) + (b / 2)", answer: "let c = ( a/2 ) + ( b/2 )", isCorrect: true),
            // An answer bank can be written with the spaces too.
            (pattern: "print( a[ 0 ] )", answer: "print(a[0])", isCorrect: true),
            (pattern: "print( a[ 0 ] )", answer: "print( a[ 0 ] )", isCorrect: true)
        ]

        for expectation in expectations {
            let result = evaluator.evaluate(answer: expectation.answer, startingCode: "", acceptedAnswers: [expectation.pattern])
            #expect(result.isCorrect == expectation.isCorrect, "\(expectation.answer) checked against \(expectation.pattern)")
        }
    }
}
