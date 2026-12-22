//
//  FreeCodingEvaluator+RedundantSyntax.swift
//  Unwrap
//

import Foundation

extension FreeCodingEvaluator {
    /// Rewrites code that Swift treats the same as a simpler form, so learners can write either one.
    func removingRedundantSyntax(from code: String) -> String {
        let code = printingValuesDirectly(in: code)
        var parentheses = RedundantParentheses(in: code)
        return parentheses?.removed() ?? code
    }

    /// print("\(total)") prints exactly what print(total) prints.
    private func printingValuesDirectly(in code: String) -> String {
        code.replacing(#/\bprint\(\s*"\\\(([^"\\]*)\)"\s*\)/#) { match in
            var depth = 0

            for character in match.1 {
                switch character {
                case "(":
                    depth += 1
                case ")":
                    depth -= 1
                case "," where depth == 0:
                    // Printing several values puts spaces between them; interpolating them doesn't.
                    return String(match.0)
                default:
                    break
                }

                // The interpolation ended early, so the string holds more than one value.
                if depth < 0 {
                    return String(match.0)
                }
            }

            return depth == 0 ? "print(\(match.1))" : String(match.0)
        }
    }
}

/// Finds parentheses that wrap a whole condition or value, as in if (a == b) {, return (a * b) or { (a * b) }.
/// Parentheses that do some work are left alone: tuples, groups inside a larger expression, and conditions
/// that need them around a trailing closure.
private struct RedundantParentheses {
    /// What must come straight after the closing parenthesis for it to end the condition or value.
    private enum Ending {
        case openingBrace, closingBrace, elseKeyword, endOfStatement
    }

    /// One pair of parentheses, square brackets, or braces.
    private struct Group {
        var close = 0

        /// A comma directly inside makes this a tuple, a collection, or a list of arguments.
        var hasComma = false

        /// There is a closure or other block somewhere inside.
        var hasBraces = false
    }

    private var characters: [Character]
    private var groups = [Int: Group]()

    /// Fails when the brackets don't pair up: that code doesn't compile, so there is nothing to simplify.
    init?(in code: String) {
        characters = Array(code)

        // Brackets inside strings and comments are text rather than code.
        let isLiteral = FreeCodingEvaluator.literalCharacters(in: code)
        let closers: [Character: Character] = [")": "(", "]": "[", "}": "{"]
        var open = [Int]()

        for offset in characters.indices where isLiteral[offset] == false {
            switch characters[offset] {
            case "(", "[", "{":
                open.append(offset)
                groups[offset] = Group()
            case ")", "]", "}":
                guard let start = open.popLast(), characters[start] == closers[characters[offset]] else {
                    return nil
                }

                groups[start]?.close = offset

                if let parent = open.last, characters[start] == "{" || groups[start]?.hasBraces == true {
                    groups[parent]?.hasBraces = true
                }
            case ",":
                if let parent = open.last {
                    groups[parent]?.hasComma = true
                }
            case ";":
                // Statements can only be separated inside braces.
                if let parent = open.last, characters[parent] != "{" {
                    return nil
                }
            default:
                break
            }
        }

        if open.isEmpty == false {
            return nil
        }
    }

    /// The code with every redundant pair of parentheses replaced by spaces.
    mutating func removed() -> String {
        var offset = 0

        while offset < characters.count {
            if groups[offset] != nil, characters[offset] == "{" {
                // A function or closure can be nothing but the value it returns.
                offset += 1
                unwrap(from: offset, endingWith: .closingBrace)
            } else if isWord(characters[offset]) {
                let word = word(at: offset)
                offset += word.count

                switch word {
                case "if", "while", "where", "switch":
                    unwrap(from: offset, endingWith: .openingBrace)
                case "guard":
                    unwrap(from: offset, endingWith: .elseKeyword)
                case "return", "optionalreturn":
                    // Accepted answers say optionalreturn where learners can leave return out.
                    unwrap(from: offset, endingWith: .endOfStatement)
                default:
                    break
                }
            } else {
                offset += 1
            }
        }

        return String(characters)
    }

    /// Removes the parentheses that come next when they wrap everything up to the expected ending,
    /// then looks again in case they were doubled, as in ((a == b)).
    private mutating func unwrap(from start: Int, endingWith ending: Ending) {
        var start = start

        while let open = firstNonSpace(from: start, skippingLines: ending == .closingBrace),
              characters[open] == "(",
              let group = groups[open],
              isRedundant(group, openingAt: open, endingWith: ending) {
            characters[open] = " "
            characters[group.close] = " "
            start = open + 1
        }
    }

    private func isRedundant(_ group: Group, openingAt open: Int, endingWith ending: Ending) -> Bool {
        // A tuple needs its parentheses, and so does a condition that contains a closure.
        if group.hasComma {
            return false
        }

        if group.hasBraces, ending == .openingBrace || ending == .elseKeyword {
            return false
        }

        // There must be something inside, and it can't be a binding or a pattern: if (let a = b) doesn't compile.
        guard let first = firstNonSpace(from: open + 1, skippingLines: true), first != group.close,
              ["let", "var", "case"].contains(word(at: first)) == false else {
            return false
        }

        let next = firstNonSpace(from: group.close + 1, skippingLines: true)

        switch ending {
        case .openingBrace:
            return next.map { characters[$0] == "{" } ?? false
        case .closingBrace:
            return next.map { characters[$0] == "}" } ?? false
        case .elseKeyword:
            return next.map { word(at: $0) == "else" } ?? false
        case .endOfStatement:
            // Nothing more can follow on this line, and no operator can carry the value onto the next one.
            let sameLine = firstNonSpace(from: group.close + 1, skippingLines: false)
            let endsLine = sameLine.map { characters[$0].isNewline || ";}".contains(characters[$0]) } ?? true
            let startsAfresh = next.map { isWord(characters[$0]) || ";}".contains(characters[$0]) } ?? true
            return endsLine && startsAfresh
        }
    }

    private func firstNonSpace(from start: Int, skippingLines: Bool) -> Int? {
        characters[start...].firstIndex { character in
            character.isWhitespace == false || (character.isNewline && skippingLines == false)
        }
    }

    private func word(at start: Int) -> String {
        String(characters[start...].prefix(while: isWord))
    }

    private func isWord(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }
}
