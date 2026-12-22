//
//  FreeCodingEvaluator.swift
//  Unwrap
//

import Foundation

struct FreeCodingEvaluator {
    struct Evaluation: Equatable {
        let isCorrect: Bool
        let matches: [String]
    }

    func evaluate(answer: String, startingCode: String, acceptedAnswers: [String]) -> Evaluation {
        var code = removingComments(from: answer.normalizingSmartQuotes())
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Matching is relaxed about spaces and treats a semicolon as a line break, so anything
        // Swift is strict about has to be checked first.
        guard hasValidSpacing(code) else {
            return Evaluation(isCorrect: false, matches: [])
        }

        if startingCode.isEmpty == false, code.hasPrefix(startingCode) {
            code.removeFirst(startingCode.count)
            code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        code = removingRedundantSyntax(from: code)
        let acceptedAnswers = acceptedAnswers.map(removingRedundantSyntax)

        // Try the full solution first. Some exercises require printing the result.
        let result = match(code, against: acceptedAnswers)
        guard result.isCorrect == false, let solution = removingSampleCalls(from: code) else { return result }
        return match(solution, against: acceptedAnswers)
    }

    private func match(_ code: String, against acceptedAnswers: [String]) -> Evaluation {
        let anonymizedAnswer = code
            .toAnonymizedVariables()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard anonymizedAnswer.isEmpty == false else {
            return Evaluation(isCorrect: false, matches: [])
        }

        let range = NSRange(anonymizedAnswer.startIndex..., in: anonymizedAnswer)

        for acceptedAnswer in acceptedAnswers {
            let anonymizedAcceptedAnswer = acceptedAnswer.toAnonymizedVariables()
            guard let expression = try? expression(from: anonymizedAcceptedAnswer),
                  let match = expression.firstMatch(in: anonymizedAnswer, range: range),
                  literalsMatch(in: code, template: acceptedAnswer) else {
                continue
            }

            let matches = (1..<match.numberOfRanges).compactMap { index -> String? in
                guard let range = Range(match.range(at: index), in: anonymizedAnswer) else { return nil }
                return String(anonymizedAnswer[range])
            }

            return Evaluation(isCorrect: true, matches: matches)
        }

        return Evaluation(isCorrect: false, matches: [])
    }

    /// Allow a learner to try their function or print their result on separate lines.
    /// Only remove calls that refer to the declaration at the start of the solution.
    private func removingSampleCalls(from code: String) -> String? {
        guard let declaration = code.prefixMatch(of: #/(func|let|var)\s+([A-Za-z_]\w*)\b/#) else { return nil }
        let name = declaration.2
        var solution = code[...]

        while let newline = solution.lastIndex(of: "\n") {
            var line = solution[solution.index(after: newline)...].trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                // A comment between calls also leaves an empty line.
                solution = solution[..<newline]
                continue
            }
            if line.last == ";" {
                line = line.dropLast().trimmingCharacters(in: .whitespaces)
            }

            let printed = line.wholeMatch(of: #/print\(\s*(.+?)\s*\)/#)?.1

            if declaration.1 == "func" {
                let call = printed ?? line[...]
                guard call.wholeMatch(of: #/([A-Za-z_]\w*)\([^();{}]*\)/#)?.1 == name else { break }
            } else if printed != name {
                break
            }

            solution = solution[..<newline]
        }

        return solution.endIndex == code.endIndex ? nil : String(solution)
    }

    /// Compare the literal text before normalization discards meaningful spaces. A space means something
    /// in a regular expression too: [ a] matches one and [a] doesn't.
    /// Interpolated expressions are checked by the normal code matcher.
    private func literalsMatch(in answer: String, template: String) -> Bool {
        func segments(in code: String) -> [Substring] {
            SwiftSyntaxGrammar().tokens(in: code).compactMap { token in
                token.kind == .string || token.kind == .regex ? code[token.range] : nil
            }
        }

        return segments(in: answer).elementsEqual(segments(in: template)) { actual, expected in
            actual == expected || expected.wholeMatch(of: #/"[0-9]+_STRING"/#) != nil
        }
    }

    /// Removes comments from the learner's code, so they neither break a correct answer nor make
    /// commented-out code count. Each comment becomes a space, just as Swift treats it, and the
    /// Swift tokenizer leaves anything that only looks like a comment inside a string alone.
    func removingComments(from code: String) -> String {
        let comments = SwiftSyntaxGrammar()
            .tokens(in: code)
            .filter { $0.kind == .comment || $0.kind == .documentationComment }
            .sorted { $0.range.lowerBound < $1.range.lowerBound }

        var result = ""
        var position = code.startIndex

        for comment in comments where comment.range.lowerBound >= position {
            result += code[position..<comment.range.lowerBound]
            result += " "
            position = comment.range.upperBound
        }

        result += code[position...]
        return result
    }

    func expression(from input: String) throws -> NSRegularExpression {
        guard input.isEmpty == false else {
            throw PracticeContentError.invalidContent("Free Coding answer")
        }

        var expression = input
        let escapedCharacters = ["\\", "(", ")", "[", "]", "{", "}", "+", "-", "*", ">", "^", "$", ".", "?"]

        for character in escapedCharacters {
            expression = expression.replacing(character, with: "\\\(character)")
        }

        // Spaces beside punctuation are a matter of style, but the space between two words has to be there:
        // returntrue and elseif are not Swift. An anonymized name such as &1& is a word too.
        expression = expression.replacingOccurrences(
            of: #"(?<![A-Za-z0-9_]|[0-9][&@%§#]) | (?![A-Za-z0-9_]|[&@%§#][0-9])"#,
            with: " *",
            options: .regularExpression
        )

        // Accepted answers write optionalreturn where learners can either write return or leave it out.
        expression = expression.replacing(#/optionalreturn \*?/#, with: #"(?:return\s+)?"#)

        // Type annotations are optional, including optional types such as String?.
        expression = expression.replacingOccurrences(
            of: #"(letvar|let|var) (&[1-9]+&)(:[\[\]A-Za-z0-9\\?]+)"#,
            with: "$1 $2(?:$3)?",
            options: .regularExpression
        )
        expression = expression.replacing(",", with: "\\s*,\\s*")
        expression = expression.replacing(":", with: "\\s*:\\s*")
        expression = expression.replacing("?\\s*:\\s*", with: "?:")

        // Code can carry on over a line break after a closing bracket, as in a brace on a line of its own, but
        // not with ( or [, which Swift reads as the start of a new statement rather than a call or a subscript,
        // and not with the quote that ends a string.
        let lineBreak = #"(?: *|\s*(?![(\["]))"#

        // So the ( of a call stays on the line of the name or bracket before it, while one that groups a value
        // can start a line. The ( of an interpolation is left attached to its backslash.
        let callee = #"[\w&@%§#)\]?!>]"#
        expression = expression.replacingOccurrences(of: #"(?<!\#(callee)|\\)\\\("#, with: #"\\s*\\("#, options: .regularExpression)
        expression = expression.replacingOccurrences(of: #"(?<=\#(callee))\\\("#, with: #" *\\("#, options: .regularExpression)
        expression = expression.replacing("\\)", with: "\\)\(lineBreak)")
        expression = expression.replacing("\\{", with: "\\s*\\{\\s*")
        expression = expression.replacing("\\}", with: "\\s*\\}\(lineBreak)")
        expression = expression.replacing("letvar", with: "(?:let|var)")

        // Swift reads a!=b as a! = b, so != only compares two values when it doesn't touch the one before it.
        expression = expression.replacing("!=", with: #"(?<=[\s(\[\{,;:])!="#)

        for counter in 0...10 {
            expression = expression.replacing("\(counter)_STRING", with: "([^\"]+)")
            expression = expression.replacing("\(counter)_NUMBER", with: "([0-9][0-9_]*\\.?[0-9]?)")
        }

        // Swift is case-sensitive, so the match is too: neither string nor Print compiles.
        return try NSRegularExpression(pattern: "\\A(?:\(expression))\\z")
    }
}
