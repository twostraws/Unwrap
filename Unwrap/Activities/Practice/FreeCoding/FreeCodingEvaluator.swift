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

        if startingCode.isEmpty == false, code.hasPrefix(startingCode) {
            code.removeFirst(startingCode.count)
            code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        }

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

    /// Compare the literal text before normalization discards meaningful spaces
    /// and case. Interpolated expressions are checked by the normal code matcher.
    private func literalsMatch(in answer: String, template: String) -> Bool {
        func segments(in code: String) -> [Substring] {
            SwiftSyntaxGrammar().tokens(in: code).compactMap { token in
                token.kind == .string ? code[token.range] : nil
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
        let escapedCharacters = ["(", ")", "[", "]", "{", "}", "+", "-", "*", ">", "^", "$", ".", "?"]

        for character in escapedCharacters {
            expression = expression.replacing(character, with: "\\\(character)")
        }

        // Type annotations are optional, including optional types such as String?.
        expression = expression.replacingOccurrences(
            of: #"(letvar|let|var) (&[1-9]+&)(:[\[\]A-Za-z0-9\\?]+)"#,
            with: "$1 $2(?:$3)?",
            options: .regularExpression
        )
        expression = expression.replacing("\\(", with: "\\s*\\(")
        expression = expression.replacing("\\)", with: "\\)\\s*")
        expression = expression.replacing(",", with: "\\s*,\\s*")
        expression = expression.replacing(":", with: "\\s*:\\s*")
        expression = expression.replacing("\\{", with: "\\s*\\{\\s*")
        expression = expression.replacing("\\}", with: "\\s*\\}\\s*")
        expression = expression.replacing("letvar", with: "(?:let|var)")

        for counter in 0...10 {
            expression = expression.replacing("\(counter)_STRING", with: "([^\"]+)")
            expression = expression.replacing("\(counter)_NUMBER", with: "([0-9][0-9_]*\\.?[0-9]?)")
        }

        expression = expression.replacing("?\\s*:\\s*", with: "?:")

        // Accepted answers write optionalreturn where learners can either write return or leave it out.
        expression = expression.replacing("optionalreturn ", with: #"(?:return\s+)?"#)
        expression = expression.replacing(" ", with: " *")
        return try NSRegularExpression(pattern: "\\A(?:\(expression))\\z", options: .caseInsensitive)
    }
}
