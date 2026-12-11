//
//  FreeCodingEditorStateTests.swift
//  UnwrapTests
//

import SwiftUI
import Testing
@testable import Unwrap

@Suite("Free Coding editor")
struct FreeCodingEditorStateTests {
    @Test("Symbols inserted in the middle of Free Coding leave the cursor where the learner is typing")
    func editorKeepsCursorPosition() {
        var editor = FreeCodingEditorState(source: "print name)", colorScheme: .light)
        let text = editor.attributedText
        editor.selection = AttributedTextSelection(
            insertionPoint: text.index(text.startIndex, offsetByCharacters: 5)
        )

        editor.insert("(", colorScheme: .light)
        editor.insert("\"", colorScheme: .light)
        #expect(editor.source == "print(\" name)")

        guard case .insertionPoint(let cursor) = editor.selection.indices(in: editor.attributedText) else {
            Issue.record("Expected a single insertion point.")
            return
        }

        let edited = editor.attributedText
        #expect(edited.characters.distance(from: edited.startIndex, to: cursor) == 7)
    }

    @Test("A symbol typed over selected code replaces the selection")
    func insertReplacesSelection() {
        var editor = FreeCodingEditorState(source: "let total = count", colorScheme: .light)
        let text = editor.attributedText
        let selectionStart = text.index(text.startIndex, offsetByCharacters: 12)
        editor.selection = AttributedTextSelection(range: selectionStart..<text.endIndex)

        editor.insert("[", colorScheme: .light)

        #expect(editor.source == "let total = [")
    }

    @Test("Switching between light and dark mode recolors the code without moving the cursor")
    func colorSchemeChangeKeepsCursor() {
        let source = "let name = \"Taylor\"\nprint(name)"
        var editor = FreeCodingEditorState(source: source, colorScheme: .light)
        let lightText = editor.attributedText
        editor.selection = AttributedTextSelection(
            insertionPoint: lightText.index(lightText.startIndex, offsetByCharacters: 4)
        )

        editor.rehighlight(colorScheme: .dark)

        #expect(editor.attributedText != lightText)
        #expect(editor.attributedText == SwiftCodeHighlighter().attributedString(for: source, colorScheme: .dark))
        #expect(editor.source == source)
        #expect(cursorOffset(in: editor) == 4)
    }

    @Test("Emoji and combining accents survive rehighlighting and typing")
    func multiScalarCharacters() {
        let source = "let greeting = \"Hi 👋🏽 cafe\u{301}\"\nprint(greeting)"
        var editor = FreeCodingEditorState(source: source, colorScheme: .light)

        editor.rehighlight(colorScheme: .dark)
        #expect(editor.source.unicodeScalars.elementsEqual(source.unicodeScalars))
        #expect(editor.attributedText == SwiftCodeHighlighter().attributedString(for: source, colorScheme: .dark))

        editor.insert("!", colorScheme: .dark)
        #expect(editor.source.unicodeScalars.elementsEqual("\(source)!".unicodeScalars))
    }

    /// The cursor's position in characters, or nil when a range of text is selected.
    private func cursorOffset(in editor: FreeCodingEditorState) -> Int? {
        guard case .insertionPoint(let cursor) = editor.selection.indices(in: editor.attributedText) else {
            return nil
        }

        let text = editor.attributedText
        return text.characters.distance(from: text.startIndex, to: cursor)
    }
}
