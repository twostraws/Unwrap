//
//  GeneratedPracticeRegressionTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

@Suite("Generated practice questions")
struct GeneratedPracticeRegressionTests {
    @Test("Spot the Error substitutes identifiers without introducing extra Swift keywords")
    func spotErrorIdentifiers() throws {
        let questions = try Bundle.main.decode([SpotErrorContent].self, from: "SpotTheError.json")
        let grammar = SwiftSyntaxGrammar()

        for question in questions {
            for replacement in question.replacements where replacement.name.hasSuffix("_NAME") {
                for name in replacement.values {
                    let kinds = grammar.tokens(in: name).map(\.kind)
                    #expect(kinds == [.identifier], "SpotTheError-\(question.file) uses \(name) for \(replacement.name)")
                }
            }
        }
    }

    @Test("Type Checker shows ten distinct declarations even when the random source repeats")
    func uniqueTypeCheckerChoices() {
        let sources: [any RandomProviding] = [SeededRandomSource(seed: 67), ScriptedRandomSource([])]
        for source in sources {
            let state = TypeCheckerQuestionState(random: source)
            #expect(Set(state.choices.map(\.code)).count == 10)
        }
    }

    @Test("The band solution calls its variadic function with names to print")
    func bandSolution() throws {
        let questions = try Bundle.main.decode([RearrangeLinesContent].self, from: "RearrangeTheLines.json")
        let band = try #require(questions.first { $0.code.contains("func makeBand(") })
        let lastLine = try #require(band.code.split(separator: "\n").last)
        #expect(lastLine.wholeMatch(of: #/makeBand\(names: "[^"]+"(, "[^"]+")+\)/#) != nil)
    }

    @Test("The bird solution creates an Eagle so the conditional cast reaches a print statement")
    func birdSolution() throws {
        let questions = try Bundle.main.decode([RearrangeLinesContent].self, from: "RearrangeTheLines.json")
        let bird = try #require(questions.first { $0.code.contains("class Eagle: Bird") })
        #expect(bird.code.contains("let bird: Bird = Eagle()\nif let eagle = bird as? Eagle"))
    }
}
