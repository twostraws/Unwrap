//
//  PracticeTapToCodeStateTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

@Suite("Tap to Code")
struct TapToCodeStateTests {
    @Test("Tapping tokens between zones preserves the exact multiset")
    func tappingPreservesContent() {
        var state = makeState()
        let expectedTokens = Set(state.correctTokens)
        let firstToken = state.availableTokens[0]

        let firstMove = state.tap(tokenID: firstToken.id)
        #expect(firstMove)
        #expect(state.usedTokens == [firstToken])
        #expect(state.availableTokens.count == 2)
        #expect(Set(state.usedTokens + state.availableTokens) == expectedTokens)

        let secondMove = state.tap(tokenID: firstToken.id)
        #expect(secondMove)
        #expect(state.usedTokens.isEmpty)
        #expect(state.availableTokens.count == 3)
        let invalidMove = state.tap(tokenID: 999)
        #expect(invalidMove == false)
    }

    @Test("Dragging moves tokens within and between the two areas, ignoring unknown tokens and targets")
    func reordering() {
        let tokens = makeTokens()
        var state = makeState(
            correctTokens: tokens,
            usedTokens: [tokens[0], tokens[1]],
            availableTokens: [tokens[2]]
        )

        let movedToFront = state.moveTokens(withIDs: [tokens[1].id], to: .used, before: tokens[0].id)
        #expect(movedToFront)
        #expect(state.usedTokens == [tokens[1], tokens[0]])

        let movedToEnd = state.moveTokens(withIDs: [tokens[1].id], to: .used, before: nil)
        #expect(movedToEnd)
        #expect(state.usedTokens == [tokens[0], tokens[1]])
        #expect(state.availableTokens == [tokens[2]])

        let draggedIn = state.moveTokens(withIDs: [tokens[2].id], to: .used, before: tokens[1].id)
        #expect(draggedIn)
        #expect(state.usedTokens == [tokens[0], tokens[2], tokens[1]])
        #expect(state.availableTokens.isEmpty)

        let draggedOut = state.moveTokens(withIDs: [tokens[0].id], to: .available, before: nil)
        #expect(draggedOut)
        #expect(state.usedTokens == [tokens[2], tokens[1]])
        #expect(state.availableTokens == [tokens[0]])

        let snapshot = state
        let unknownMove = state.moveTokens(withIDs: [999], to: .used, before: nil)
        let unknownTarget = state.moveTokens(withIDs: [tokens[2].id], to: .used, before: 999)
        let targetInOtherArea = state.moveTokens(withIDs: [tokens[2].id], to: .used, before: tokens[0].id)
        let ontoItself = state.moveTokens(withIDs: [tokens[2].id], to: .used, before: tokens[2].id)
        #expect(unknownMove == false)
        #expect(unknownTarget == false)
        #expect(targetInOtherArea == false)
        #expect(ontoItself == false)
        #expect(state == snapshot)
    }

    @Test("Only a complete answer in the right order is accepted")
    func exactOrderAndLocking() {
        let tokens = makeTokens()
        var incomplete = makeState(
            correctTokens: tokens,
            usedTokens: [tokens[0], tokens[1]],
            availableTokens: [tokens[2]]
        )
        #expect(incomplete.isReadyToSubmit == false)
        let incompleteResult = incomplete.submit()
        #expect(incompleteResult == nil)

        var wrong = makeState(
            correctTokens: tokens,
            usedTokens: [tokens[2], tokens[1], tokens[0]],
            availableTokens: []
        )
        let wrongResult = wrong.submit()
        #expect(wrongResult == .incorrect)
        #expect(wrong.isLocked)

        let lockedState = wrong
        let lockedTap = wrong.tap(tokenID: tokens[0].id)
        let lockedMove = wrong.moveTokens(withIDs: [tokens[0].id], to: .available, before: nil)
        #expect(lockedTap == false)
        #expect(lockedMove == false)
        #expect(wrong == lockedState)
        let repeatedResult = wrong.submit()
        #expect(repeatedResult == nil)

        var correct = makeState(
            correctTokens: tokens,
            usedTokens: tokens,
            availableTokens: []
        )
        let correctResult = correct.submit()
        #expect(correctResult == .correct)
    }

    @Test("Duplicate token text remains distinguishable by stable identity")
    func duplicateTextIdentity() {
        let state = TapToCodeQuestionState(
            prompt: "Build it.",
            existingCode: "",
            components: ["value", "value", "value"],
            random: SeededRandomSource(seed: 1)
        )

        #expect(Set(state.correctTokens.map(\.id)).count == 3)
        #expect(Set(state.correctTokens.map(\.text)) == ["value"])
    }

    @Test("Swapping visually identical duplicate tokens is still correct")
    func swappedDuplicateSubmission() {
        let correctTokens = ["{", "value", "}", "}"].enumerated().map {
            TapToCodeToken(
                id: $0.offset,
                text: $0.element
            )
        }
        var state = makeState(
            correctTokens: correctTokens,
            usedTokens: [correctTokens[0], correctTokens[1], correctTokens[3], correctTokens[2]],
            availableTokens: []
        )

        #expect(state.usedTokens.map(\.id) != state.correctTokens.map(\.id))
        #expect(state.usedTokens.map(\.text) == state.correctTokens.map(\.text))
        #expect(state.submit() == .correct)
    }

    @Test("A listed alternative order is as correct as the canonical one, and nothing else is")
    func alternativeSolutions() {
        let tokens = makeTokens()
        let alternative = [tokens[1], tokens[0], tokens[2]]
        let alternativeSolutions = [alternative.map(\.text)]

        var swapped = makeState(
            correctTokens: tokens,
            alternativeSolutions: alternativeSolutions,
            usedTokens: alternative,
            availableTokens: []
        )
        #expect(swapped.submit() == .correct)

        var canonical = makeState(
            correctTokens: tokens,
            alternativeSolutions: alternativeSolutions,
            usedTokens: tokens,
            availableTokens: []
        )
        #expect(canonical.submit() == .correct)

        var unlisted = makeState(
            correctTokens: tokens,
            alternativeSolutions: alternativeSolutions,
            usedTokens: [tokens[2], tokens[1], tokens[0]],
            availableTokens: []
        )
        #expect(unlisted.submit() == .incorrect)

        // An alternative is a whole answer, so part of one can't be submitted.
        var incomplete = makeState(
            correctTokens: tokens,
            alternativeSolutions: [[tokens[1].text, tokens[0].text]],
            usedTokens: [tokens[1], tokens[0]],
            availableTokens: [tokens[2]]
        )
        #expect(incomplete.submit() == nil)
    }

    @Test(
        "An alternative order that drops, repeats, or invents code is reported as invalid content",
        arguments: [[0, 1], [0, 1, 1], [0, 1, 3], [-1, 0, 1], [0, 1, 2, 2]]
    )
    func invalidAlternativeOrder(order: [Int]) {
        let bank = #"[{"question": "Build it.", "existingCode": "", "components": ["a", "b", "c"], "alternativeOrders": [\#(order)]}]"#
        let factory = PracticeQuestionFactory(user: User(), random: SeededRandomSource(seed: 1)) { _ in
            Data(bank.utf8)
        }

        #expect(throws: PracticeContentError.invalidContent("TapToCode.json")) {
            try factory.makeQuestion(for: .tapToCode)
        }
    }

    @Test("Joining two strings is correct whichever string comes first", arguments: 0..<10)
    func joinedInEitherOrder(seed: Int) throws {
        let question = try shippedQuestion(containing: "joins these two strings together", seed: seed)
        let tokens = question.correctTokens
        try #require(tokens.count == 6)

        // let joined = first + second
        var canonical = question
        for token in tokens {
            canonical.tap(tokenID: token.id)
        }
        #expect(canonical.submit() == .correct)

        // let joined = second + first
        var swapped = question
        for index in [0, 1, 2, 5, 4, 3] {
            swapped.tap(tokenID: tokens[index].id)
        }
        #expect(swapped.submit() == .correct, "\(swapped.usedTokens.map(\.text).joined(separator: " "))")

        // joined let = first + second
        var scrambled = question
        for index in [1, 0, 2, 3, 4, 5] {
            scrambled.tap(tokenID: tokens[index].id)
        }
        #expect(scrambled.submit() == .incorrect)
    }

    @Test("The main button submits an answer, then continues once it has been marked")
    func primaryActionTitle() {
        let tokens = makeTokens()
        var state = makeState(correctTokens: tokens, usedTokens: tokens, availableTokens: [])
        #expect(state.primaryActionTitle == "Submit")

        state.submit()
        #expect(state.primaryActionTitle == "Continue")
    }

    /// Builds one shipped question, chosen by a phrase from its prompt, the way Practice builds it.
    private func shippedQuestion(containing phrase: String, seed: Int) throws -> TapToCodeQuestionState {
        let factory = PracticeQuestionFactory(user: User(), random: SeededRandomSource(seed: UInt64(seed))) { name in
            let bank = try JSONSerialization.jsonObject(with: Bundle.main.data(named: name)) as? [[String: Any]] ?? []
            let matches = bank.filter { ($0["question"] as? String)?.contains(phrase) == true }
            return try JSONSerialization.data(withJSONObject: matches)
        }

        guard case .tapToCode(let state) = try factory.makeQuestion(for: .tapToCode) else {
            throw PracticeContentError.invalidContent("TapToCode.json")
        }

        return state
    }

    private func makeState() -> TapToCodeQuestionState {
        TapToCodeQuestionState(
            prompt: "Build the code.",
            existingCode: "",
            components: ["alpha", "beta", "gamma"],
            random: SeededRandomSource(seed: 5)
        )
    }

    private func makeTokens() -> [TapToCodeToken] {
        ["alpha", "beta", "gamma"].enumerated().map {
            TapToCodeToken(
                id: $0.offset,
                text: $0.element
            )
        }
    }

    private func makeState(
        correctTokens: [TapToCodeToken],
        alternativeSolutions: [[String]] = [],
        usedTokens: [TapToCodeToken],
        availableTokens: [TapToCodeToken]
    ) -> TapToCodeQuestionState {
        TapToCodeQuestionState(
            prompt: "Build the code.",
            existingCode: "",
            correctTokens: correctTokens,
            alternativeSolutions: alternativeSolutions,
            usedTokens: usedTokens,
            availableTokens: availableTokens
        )
    }
}
