//
//  PythonStringScanner.swift
//  Unwrap
//

/// Python allows the enclosing quote to be reused in a replacement field.
/// Match the full literal while recording the fields to highlight as code.
nonisolated enum PythonStringScanner {
    case text(delimiter: String, interpolated: Bool, raw: Bool)
    case field(raw: Bool)
    case group
    case format(raw: Bool)

    private static let prefixes: Set<String> = ["", "b", "u", "r", "f", "t", "br", "rb", "fr", "rf", "tr", "rt"]

    private static func opening(in source: String, at index: inout String.Index) -> Self? {
        var quote = index
        for _ in 0..<2 where quote < source.endIndex && "bBuUrRfFtT".contains(source[quote]) {
            source.formIndex(after: &quote)
        }

        guard quote < source.endIndex, source[quote] == "\"" || source[quote] == "'" else { return nil }
        let prefix = source[index..<quote].lowercased()
        guard prefixes.contains(prefix) else { return nil }

        let triple = String(repeating: String(source[quote]), count: 3)
        let delimiter = source[quote...].hasPrefix(triple) ? triple : String(source[quote])
        index = source.index(quote, offsetBy: delimiter.count)
        return .text(delimiter: delimiter, interpolated: prefix.contains("f") || prefix.contains("t"), raw: prefix.contains("r"))
    }

    /// A named Unicode escape can be the fill character of a format specifier.
    /// Its braces belong to the escape, except when the literal is raw.
    private static func afterBackslash(in source: String, at next: String.Index, raw: Bool) -> String.Index {
        guard next < source.endIndex else { return next }
        if !raw, source[next...].hasPrefix("N{") {
            var end = source.index(next, offsetBy: 2)
            while end < source.endIndex, source[end].isLetter || source[end].isNumber || " -".contains(source[end]) {
                source.formIndex(after: &end)
            }
            if end < source.endIndex, source[end] == "}" {
                source.formIndex(after: &end)
            }
            return end
        }
        // Backslashes can escape quotes, even in raw strings, but not braces.
        if source[next] == "{" || source[next] == "}" { return next }
        return source.index(after: next)
    }

    static func end(
        in source: String,
        from start: String.Index,
        interpolations: StringInterpolations? = nil
    ) -> String.Index? {
        var index = start
        guard let literal = opening(in: source, at: &index) else { return nil }

        // Use an explicit stack so deeply nested input doesn't recurse.
        var stack = [literal]
        var recovery: (end: String.Index, expression: String.Index?)?
        var fieldDepth = 0
        var expressionStart: String.Index?

        func mark(_ range: Range<String.Index>) {
            if let expressionStart {
                interpolations?.expression(expressionStart..<range.lowerBound, depth: fieldDepth)
            }
            interpolations?.token(.operator, range, depth: fieldDepth)
            expressionStart = nil
        }

        scan: while index < source.endIndex, let mode = stack.last {
            let character = source[index]
            let next = source.index(after: index)
            // Nested format fields belong to this literal. Any strings inside
            // an expression will record their own fields when it is scanned.
            let record = stack.count == fieldDepth + 1

            if character.isSourceNewline, case let .text(delimiter, _, _) = literal, delimiter.count == 1 {
                // Only expressions can span lines in a short literal, including
                // those nested inside a format specification such as {n:>{w}}.
                if record, case .format = mode { break scan }
                if stack.count == 2, recovery == nil {
                    recovery = (index, expressionStart)
                }
            }

            switch (mode, character) {
            case (.text(_, true, _), "{") where next < source.endIndex && source[next] == "{":
                index = source.index(after: next)

            case let (.text(_, true, raw), "{"), let (.format(raw), "{"):
                if record {
                    fieldDepth += 1
                    mark(index..<next)
                    expressionStart = next
                }
                stack.append(.field(raw: raw))
                index = next

            case (.field, "}"), (.format, "}"):
                if record {
                    mark(index..<next)
                    fieldDepth -= 1
                    if fieldDepth == 0 { recovery = nil }
                }
                stack.removeLast()
                index = next

            case let (.text(_, _, raw), "\\"), let (.format(raw), "\\"):
                index = afterBackslash(in: source, at: next, raw: raw)

            case let (.text(delimiter, _, _), _):
                if source[index...].hasPrefix(delimiter) {
                    index = source.index(index, offsetBy: delimiter.count)
                    stack.removeLast()
                } else if character.isSourceNewline, delimiter.count == 1 {
                    break scan
                } else {
                    index = next
                }

            case let (.field(raw), ":"):
                if record { mark(index..<next) }
                stack[stack.count - 1] = .format(raw: raw)
                index = next

            case (.field, "!") where record && next < source.endIndex && "sra".contains(source[next]):
                let end = source.index(after: next)
                mark(index..<end)
                index = end

            case (.field, "=") where record:
                // A debug '=' ends the expression without assigning to it.
                let previous = source[source.index(before: index)]
                let following = source[next...].first { !$0.isWhitespace }
                if !"!<>=".contains(previous), following.map({ "!:}#".contains($0) }) ?? true {
                    mark(index..<next)
                    expressionStart = next
                }
                index = next

            case (.field, "#"), (.group, "#"):
                while index < source.endIndex, !source[index].isSourceNewline {
                    source.formIndex(after: &index)
                }

            case (.field, _), (.group, _):
                if "([{".contains(character) {
                    stack.append(.group)
                } else if case .group = mode, ")]}".contains(character) {
                    stack.removeLast()
                } else if let nested = opening(in: source, at: &index) {
                    stack.append(nested)
                    continue
                }
                index = next

            case (.format, _):
                // A '#' in a format specification (e.g. #08x) isn't a comment.
                index = next
            }
        }
        // Recover the next line for an unfinished outer field. Walk nested
        // unfinished literals just once, even for many incomplete lines.
        if stack.count == 2, let recovery {
            // Discard speculative markers from the next statement before it
            // is scanned again. Only the original outer expression survives.
            interpolations?.discardSpans(after: recovery.end)
            if let start = recovery.expression {
                interpolations?.expression(start..<recovery.end)
            }
            return recovery.end
        }
        if let expressionStart {
            interpolations?.expression(expressionStart..<index, depth: fieldDepth)
        }
        return index
    }
}
