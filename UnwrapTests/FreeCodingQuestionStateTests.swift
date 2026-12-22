//
//  FreeCodingQuestionStateTests.swift
//  UnwrapTests
//

import SwiftUI
import Testing
@testable import Unwrap

@Suite("Free Coding question state")
struct FreeCodingQuestionStateTests {
    private let content = FreeCodingContent(
        question: "Print the language.",
        hint: "Use print().",
        startingCode: "let language = \"Swift\"",
        answers: ["print(language)"]
    )

    @Test("A question built from content starts with its starting code on its own line")
    func initialStateFromContent() {
        var state = FreeCodingQuestionState(content: content)

        #expect(state.prompt == content.question)
        #expect(state.hint == content.hint)
        #expect(state.startingCode == content.startingCode)
        #expect(state.acceptedAnswers == content.answers)
        #expect(state.phase == .editing)
        #expect(state.outcome == nil)
        #expect(state.editor.source == "let language = \"Swift\"\n")

        // The cursor starts below the starting code, so the learner's first keystroke goes on the new line.
        state.insert("p", colorScheme: .light)
        #expect(state.editor.source == "let language = \"Swift\"\np")
    }

    @Test("A question with no starting code starts with an empty editor")
    func emptyStartingCode() {
        let state = FreeCodingQuestionState(
            content: FreeCodingContent(question: "Print hello.", hint: "Use print().", startingCode: "", answers: ["print(\"hello\")"])
        )

        #expect(state.editor.source.isEmpty)
    }

    @Test("Practice keeps accepting attempts after several wrong answers")
    func repeatedWrongAnswers() {
        var state = FreeCodingQuestionState(content: content)

        for attempt in ["print(\"language\")", "print(lang)", "language"] {
            state.updateEditor(editor(containing: attempt))
            #expect(state.check() == .retryableIncorrect)
            #expect(state.phase == .editing)
            #expect(state.outcome == nil)
        }

        state.updateEditor(editor(containing: "print(language)"))
        #expect(state.check() == .correct)
        #expect(state.outcome == .correct)
    }

    @Test("A correct Challenge answer locks as correct")
    func correctChallengeAnswer() {
        var state = FreeCodingQuestionState(content: content)
        state.updateEditor(editor(containing: "print(language)"))

        #expect(state.check(allowsRetry: false) == .correct)
        #expect(state.isLocked)
        #expect(state.outcome == .correct)
    }

    @Test("Once a Challenge answer is wrong, fixing the code can't change the result")
    func wrongChallengeAnswerIsFinal() {
        var state = FreeCodingQuestionState(content: content)
        state.updateEditor(editor(containing: "print(\"Swift\")"))
        #expect(state.check(allowsRetry: false) == .incorrect)

        let lockedSource = state.editor.source
        state.updateEditor(editor(containing: "print(language)"))
        #expect(state.editor.source == lockedSource)
        #expect(state.check(allowsRetry: false) == nil)
        #expect(state.check() == nil)
        #expect(state.outcome == .incorrect)
    }

    @Test("Locked code still follows light and dark mode")
    func lockedCodeRehighlights() {
        var state = FreeCodingQuestionState(content: content)
        state.updateEditor(editor(containing: "print(language)"))
        state.check()

        let source = state.editor.source
        state.rehighlight(colorScheme: .dark)

        #expect(state.editor.source == source)
        #expect(state.editor.attributedText == SwiftCodeHighlighter().attributedString(for: source, colorScheme: .dark))
    }

    @Test("The main button submits an answer, then continues once it has been marked")
    func primaryActionTitle() {
        var practice = FreeCodingQuestionState(content: content)
        #expect(practice.primaryActionTitle == "Submit")

        // Practice lets the learner try again, so there is still an answer to submit.
        practice.updateEditor(editor(containing: "print(lang)"))
        practice.check()
        #expect(practice.primaryActionTitle == "Submit")

        practice.updateEditor(editor(containing: "print(language)"))
        practice.check()
        #expect(practice.primaryActionTitle == "Continue")

        var challenge = FreeCodingQuestionState(content: content)
        challenge.updateEditor(editor(containing: "print(lang)"))
        challenge.check(allowsRetry: false)
        #expect(challenge.primaryActionTitle == "Continue")
    }

    /// An editor holding the starting code followed by the learner's attempt.
    private func editor(containing attempt: String) -> FreeCodingEditorState {
        FreeCodingEditorState(source: "\(content.startingCode)\n\(attempt)", colorScheme: .light)
    }
}
