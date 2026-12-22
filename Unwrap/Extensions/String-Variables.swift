//
//  String-Variables.swift
//  Unwrap
//
//  Created by Paul Hudson on 09/08/2018.
//  Copyright © 2019 Hacking with Swift.
//

import Foundation

extension String {
    // The keyboard can substitute curly quotes and apostrophes as the learner types.
    func normalizingSmartQuotes() -> String {
        replacing("\u{201C}", with: "\"")
            .replacing("\u{201D}", with: "\"")
            .replacing("\u{2018}", with: "'")
            .replacing("\u{2019}", with: "'")
    }

    /// An epic series of replacements to make some piece of code homogenized and anonymized so that variable names, function names, whitespace, etc, don't matter.
    func toAnonymizedVariables() -> String {
        var replaced = self.trimmingCharacters(in: .whitespacesAndNewlines)

        if replaced.isEmpty {
            return replaced
        }

        // Spaces just inside parentheses and square brackets are a matter of style: print( total ) is print(total).
        // Brackets that are text in a string lose theirs as well, so strings are also compared as they were typed.
        // Spaces are only looked at from the first one in a row, to keep a long row of them quick to check.
        replaced = replaced.replacingOccurrences(of: #"(?<=[(\[])[ \t]+|(?<![ \t])[ \t]+(?=[)\]])"#, with: "", options: .regularExpression)

        // Homogenize guard statement to reduce the number of possible solutions
        replaced = replaced.homogenizeGuardStatements()

        // Homogenize trailing closures: array.map { … } is always preferred to array.map({ … })
        // The parentheses only hold the method's arguments when they follow its name on the same line.
        replaced = replaced.replacingOccurrences(of: #"(\.[A-Za-z_][A-Za-z0-9_]*)[ \t]*\(\{(.*?)\}\)"#, with: "$1{$2}", options: .regularExpression)

        // Homogenize modulus to use %
        replaced = replaced.replacingOccurrences(of: #"\.isMultiple\(of: *(\d+)\)"#, with: " % $1 == 0", options: .regularExpression)

        // Replace .first with [0] to reduce the number of possible solutions. A property can start a new line
        // but a subscript can't, so the subscript goes straight after whatever the property was read from.
        replaced = replaced.replacingOccurrences(of: #"\s*\.first"#, with: "[0]", options: .regularExpression)

        // Homogenize brace style.
        replaced = replaced.replacing("\n{\n", with: " {\n")
        replaced = replaced.replacing("\n}\nelse {\n", with: "\n} else {\n")

        // Always place a line break immediately after an opening brace
        replaced = replaced.replacingOccurrences(of: "\\{(.)", with: "{\n$1", options: .regularExpression)

        // Make sure there's a line break immediately before a closing brace
        replaced = replaced.replacingOccurrences(of: "(.)\\}", with: "$1\n}", options: .regularExpression)

        // Strip any whitespace off the start of lines…
        replaced = replaced.replacingOccurrences(of: "\n[ \t]*", with: "\n", options: .regularExpression)

        // …and the end of lines
        replaced = replaced.replacingOccurrences(of: "[ \t]*\n", with: "\n", options: .regularExpression)

        // Replace semi-colons with line breaks in the unlikely event folks try to put multiple statements on a single line.
        replaced = replaced.replacing(";", with: "\n")

        // Replace ellipsis character '…' with three periods '...'. iOS has started autocorrecting to ellipsis causing marking correct answers as incorrect.
        // This must happen before the range handling below, so that (1…100) is homogenized like (1...100).
        replaced = replaced.replacing("…", with: "...")

        // Add spacing around range operators to avoid false positives that a full stop before a variable is a property access
        replaced = replaced.replacing("...", with: " ... ")
        replaced = replaced.replacing("..<", with: " ..< ")

        // Some folks, particularly those coming from Python, use Range(1...100) or (1...100) rather than just 1...100. This is legal, so we homogenize it to a regular Swift range.
        // Range() only takes a closed range, and it does the same job as parentheses.
        let range = #"\d+ +\.\.[.<] +\d+"#
        replaced = replaced.replacingOccurrences(of: #"\bRange\( *(\d+ +\.\.\. +\d+) *\)"#, with: "($1)", options: .regularExpression)

        // The parentheses in for i in(1...100) group the range just as they do after a space.
        replaced = replaced.replacingOccurrences(of: #"\bin\("#, with: "in (", options: .regularExpression)

        // Parentheses that only group a range can go, one pair at a time when they are doubled. They have to
        // stay when they belong to a call, as in Array(1...100), or when something is read from the range,
        // as in (1...100).filter: 1...100.filter asks the number 100 for its filter method.
        let groupedRange = #"(?<![A-Za-z0-9_)\]?!>])\( *(\#(range)) *\)(?!\s*[.\[])"#

        while replaced.range(of: groupedRange, options: .regularExpression) != nil {
            replaced = replaced.replacingOccurrences(of: groupedRange, with: " $1 ", options: .regularExpression)
        }

        replaced = replaced.replacingOccurrences(of: #"\( *(\#(range)) *\)"#, with: "($1)", options: .regularExpression)

        // Removing a block comment can leave several spaces between tokens.
        // Normalize these before looking for declarations and parameters.
        replaced = replaced.replacing(#/[ \t]+/#, with: " ")

        // Anonymize variable names, whether or not there are spaces before = or :.
        replaced = replaced.anonymizingComponent("(?:let|var) ([A-Za-z_][A-Za-z0-9_]*) *(?:=|:)", replacementWrapper: "&")

        // Anonymize loop variable names.
        replaced = replaced.anonymizingComponent("for ([A-Za-z_][A-Za-z0-9_]*) in", replacementWrapper: "@")

        // Anonymize function parameters. A space after the opening parenthesis isn't part of the first one's name.
        replaced = replaced.replacingOccurrences(of: #"(func +[A-Za-z_][A-Za-z0-9_]* *\() +"#, with: "$1", options: .regularExpression)
        replaced = replaced.anonymizingComponent("func +[A-Za-z_][A-Za-z0-9_]* *\\((?:([A-Za-z_]*[A-Za-z0-9_]* *[A-Za-z_][A-Za-z0-9_]*) *: *[A-Za-z_][A-Za-z0-9_]*,? *)*", replacementWrapper: "%")

        // Anonymize a closure parameter if one was provided. (This only handles single parameters, but that's enough here.)
        replaced = replaced.anonymizingComponent("\\{\n+([A-Za-z_][A-Za-z0-9_]*) in\\b", replacementWrapper: "§")

        // Anonymize function names.
        replaced = replaced.anonymizingComponent("func +([A-Za-z_][A-Za-z0-9_]*)", replacementWrapper: "#", isFunctionName: true)

        // Remove any completely blank lines.
        replaced = replaced.lines.filter { !$0.isEmpty }.joined(separator: "\n")

        // Always prefer shorthand data types.
        replaced = replaced.replacing("Array<Int>", with: "[Int]")
        replaced = replaced.replacing("Array<String>", with: "[String]")
        replaced = replaced.replacing("Array<Double>", with: "[Double]")

        replaced = replaced.replacing("Dictionary<String, String>", with: "[String: String]")
        replaced = replaced.replacing("Dictionary<String, Int>", with: "[String: Int]")
        replaced = replaced.replacing("Dictionary<String, Double>", with: "[String: Double]")

        // If folks use explicit type annotation for a collection backed up by an empty initializer, prefer removing the annotation.
        replaced = replaced.replacingOccurrences(of: #"(let|var) (&[0-9]+&) *: *\[([A-Za-z]+)\] *= *\[\]"#, with: "$1 $2 = [$3]()", options: .regularExpression)

        // Now do one last pass to remove any excess space from each line; we don't care how they indent.
        let lines = replaced.lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        replaced = lines.joined(separator: "\n")

        return replaced
    }

    /**
     Homogenize guard statements in code to reduce the number of possible solutions
     
     If an else statement of each guard is suitable for expression in one line, new lines after { and before } and extra spaces in the else block will be removed.
     - parameter code: code
     - returns: Homogenized statement
     # Example #
     ```
     guard ... else {  \n return     something   \n   } will be changed to guard ... else { return something }
     guard ... else {  \n return                 \n   } will be changed to guard ... else { return }
     guard ... else {\n   continue    \n              } will be changed to guard ... else { continue }
     ```
     */
    func homogenizeGuardStatements() -> String {
        var replaced = self

        replaced = replacingOccurrences(of: #"else *\{ *\n *return"#,
                                        with: "else { return",
                                        in: replaced,
                                        rangeRegexPattern: #"guard[ \w.()!=&|\n\t\\"\[\]]*else *\{ *\n *return *\w* *\n *\}"#)

        replaced = replacingOccurrences(of: #"else *\{ *\n *continue"#,
                                        with: "else { continue",
                                        in: replaced,
                                        rangeRegexPattern: #"guard[ \w.()!=&|\n\t\\"\[\]]*else *\{ *\n *continue *\w* *\n *\}"#)

        replaced = replacingOccurrences(of: #" *\n *\}"#,
                                        with: " }",
                                        in: replaced,
                                        rangeRegexPattern: #"guard[ \w.()!=&|\n\t\\"\[\]]*else *\{ *(return|continue) *\w* *\n *\}"#)

        replaced = replacingOccurrences(of: #" {2,}"#,
                                        with: " ",
                                        in: replaced,
                                        rangeRegexPattern: #"guard[ \w.()!=&|\n\t\\"\[\]]*else *\{ *(return|continue) *\w* *\}"#)

        return replaced
    }

    /**
     Replaces all occurrences of a target regex with a replacement in text parts that are the same as a range regex.
     
     - parameter targetRegexPattern: regex pattern for replace
     - parameter replacement: replacement text
     - parameter text: text in which we want to make changes
     - parameter rangeRegexPattern: regex pattern to find the parts of the text where the replacement will be made
     - returns: new text
     */
    fileprivate func replacingOccurrences(of targetRegexPattern: String, with replacement: String, in text: String, rangeRegexPattern: String) -> String {

        var result = text

        // Calculate a range regex and its matches in the result.
        guard let rangeRegex = try? NSRegularExpression(pattern: rangeRegexPattern, options: []) else { return text }
        let rangeMatches = rangeRegex.matches(in: result, options: [], range: NSRange(location: 0, length: result.utf16.count))

        // This is a counter of a recalculated matches from loop.
        var recalculatedMatchesCount = 0

        // Loop over the range matches and in each iteration recalculates the range and makes changes to the result with that recalculated range.
        for index in rangeMatches.indices {

            // The result could be changed and we need to get new matches with a new length of result otherwise we could get an error.
            let recalculatedMatches = rangeRegex.matches(in: result, options: [], range: NSRange(location: 0, length: result.utf16.count))
            guard recalculatedMatches.isEmpty == false else { break }

            // In the first iteration, set the recalculated matches counter to the initial value.
            if index == 0 {
                recalculatedMatchesCount = recalculatedMatches.count
            }

            // Get a recalculated range from the recalculated regex matches.
            // In some cases, the change in the result affects the number of matches found (there will be a loss in the previous iteration of the processed match due to the incorporated changes). In this case, the number of matches will be reduced and we must work with the match on index 0 in the current iteration.
            let recalculatedIndex = recalculatedMatches.indices.contains(index) ? index : 0
            let i = recalculatedMatches.count == recalculatedMatchesCount ? recalculatedIndex : 0
            guard let range = Range(recalculatedMatches[i].range, in: result) else { continue }

            // Set the recalculated matches counter to the current value.
            recalculatedMatchesCount = recalculatedMatches.count

            // Make changes to the result with the recalculated range.
            result = result.replacingOccurrences(of: targetRegexPattern, with: replacement, options: .regularExpression, range: range)
        }
        return result
    }

    /// Replaces one instances of a search with a replacement wrapper. For example, it might be asked to replace all variable names using a replacement wrapper &, so it will replace "foo", "bar", and "baz" with &1&, &2&, and &3&.
    /// The name in a function's declaration is only replaced when isFunctionName is true, so func square(square: Int) keeps its name apart from its parameter's.
    fileprivate func anonymizingComponent(_ regexString: String, replacementWrapper: String, isFunctionName: Bool = false) -> String {
        let regex = NSRegularExpression(regexString)
        let declaredFunction = isFunctionName ? "" : "(?<!func )"

        // This is a unique counter between the replacement wrappers, so that each anonymized replacement is unique: &1&, &2&, etc.
        var componentNumber = 1
        var replaced = self

        // Loop over one variable at a time until we're done.
        while let match = regex.firstMatch(in: replaced, options: [], range: NSRange(location: 0, length: replaced.utf16.count)) {
            let range = match.range(at: 1)
            let original = replaced

            if let swiftRange = Range(range, in: replaced) {
                var componentName = String(replaced[swiftRange])

                // If this has a space inside, it's probably an external parameter name; collapse it to use only internal.
                if componentName.contains(" ") {
                    // Replace the original instance of double naming.
                    replaced = replaced.replacing(componentName, with: "\(replacementWrapper)\(componentNumber)\(replacementWrapper)")

                    // Now continue using only the internal name.
                    componentName = componentName.split(separator: " ").last.map(String.init) ?? componentName
                }

                // Leave shared delimiters in place so both references in n*n match.
                // A member following a dot belongs to the receiver, not this declaration.
                replaced = replaced.replacingOccurrences(
                    of: "(?<![A-Za-z0-9_.])\(declaredFunction)\(componentName)(?![A-Za-z0-9_])",
                    with: "\(replacementWrapper)\(componentNumber)\(replacementWrapper)",
                    options: .regularExpression
                )
                componentNumber += 1
            } else {
                break
            }

            // A name that couldn't be replaced would be found again forever. That takes code that isn't
            // Swift, such as a parameter with func in front of it.
            if replaced == original {
                break
            }
        }

        return replaced
    }
}
