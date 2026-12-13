//
//  SwiftRegexScanner.swift
//  Unwrap
//

/// Cache delimiter searches within one Swift fragment, including unfinished input.
nonisolated struct SwiftRegexScanner {
    private var ends = [String.Index: String.Index]()
    private var missingHashCount = Int.max

    mutating func rawRegexEnd(
        in source: String,
        startingAt start: String.Index,
        limit: String.Index
    ) -> String.Index? {
        var delimiter = start
        var hashCount = 0

        while delimiter < limit, source[delimiter] == "#" {
            hashCount += 1
            source.formIndex(after: &delimiter)
        }

        guard hashCount > 0, delimiter < limit, source[delimiter] == "/" else { return nil }

        var cursor = source.index(after: delimiter)
        let firstContent = source[cursor..<limit].drop { $0 == " " || $0 == "\t" }
        let multiline = firstContent.first?.isSourceNewline == true
        if multiline, hashCount >= missingHashCount { return firstContent.startIndex }

        while cursor < limit {
            if !multiline, source[cursor].isSourceNewline { return cursor }
            if source[cursor] == "\\" {
                // Even an extended regex can escape a closing slash.
                source.formIndex(after: &cursor)
                if cursor < limit, !source[cursor].isSourceNewline {
                    source.formIndex(after: &cursor)
                }
                continue
            }
            if source[cursor] == "/" {
                var candidate = source.index(after: cursor)
                var matchedHashes = 0

                while candidate < limit, matchedHashes < hashCount, source[candidate] == "#" {
                    matchedHashes += 1
                    source.formIndex(after: &candidate)
                }

                if matchedHashes == hashCount {
                    return candidate
                }
            }

            source.formIndex(after: &cursor)
        }

        // An unfinished multiline opener must not hide subsequent statements.
        // A failed search also rules out longer closers in the remaining input.
        if multiline {
            missingHashCount = hashCount
            return firstContent.startIndex
        }
        return limit
    }

    // Parentheses inside a character class are literal. Cache nested classes
    // so further candidate slashes never rescan the same unfinished suffix.
    mutating func characterClassEnd(in source: String, from start: String.Index, limit: String.Index) -> String.Index {
        if let end = ends[start] { return end }

        var openings = [start]
        var cursor = source.index(after: start)
        while cursor < limit, !source[cursor].isSourceNewline {
            let index = cursor
            source.formIndex(after: &cursor)
            switch source[index] {
            case "\\":
                if cursor < limit, !source[cursor].isSourceNewline {
                    source.formIndex(after: &cursor)
                }
            case "[":
                openings.append(index)
            case "]":
                if let opening = openings.popLast() { ends[opening] = cursor }
                if openings.isEmpty { return cursor }
            default:
                break
            }
        }

        // A bare regex must end on this line. Return the scan limit to
        // reject the candidate without consuming any source in the lexer.
        for opening in openings { ends[opening] = limit }
        return limit
    }
}
