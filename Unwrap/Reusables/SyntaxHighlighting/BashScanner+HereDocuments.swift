//
//  BashScanner+HereDocuments.swift
//  Unwrap
//

nonisolated extension BashScanner {
    /// Multiple here-documents on the same command line are read in declaration order.
    mutating func queueDocument(stripsTabs: Bool) {
        input = input.drop(while: { $0 == " " || $0 == "\t" })
        guard input.first != "#" else { return }

        var rest = input
        var quote: Character?
        var ansi = false
        var expands = true
        var delimiter = ""
        while let next = rest.first {
            if quote == nil, next.isWhitespace || "()|;&<>".contains(next) { break }
            rest.removeFirst()
            if next == quote {
                quote = nil
                ansi = false
            } else if quote == nil, next == "$", rest.first == "'" || rest.first == "\"" {
                quote = rest.popFirst()
                ansi = quote == "'"
                expands = false
            } else if quote == nil, next == "$", rest.first == "(" {
                delimiter.append(next)
                delimiter.append(contentsOf: BashHereDocument.commandWord(in: &rest))
            } else if quote == nil, next == "`" {
                delimiter.append(next)
                delimiter.append(contentsOf: BashHereDocument.commandWord(in: &rest, backquoted: true))
            } else if quote == nil, next == "'" || next == "\"" {
                quote = next
                expands = false
            } else if next == "\\", ansi, let escaped = rest.popFirst() {
                delimiter.append(contentsOf: BashHereDocument.ansiEscape(escaped, in: &rest))
            } else if next == "\\", quote != "'", let escaped = rest.popFirst() {
                if escaped.isNewline { continue }
                expands = false
                if quote == "\"", !"$`\"\\".contains(escaped) { delimiter.append(next) }
                delimiter.append(escaped)
            } else {
                delimiter.append(next)
            }
        }

        guard rest.startIndex != input.startIndex else { return }
        take(input[..<rest.startIndex], as: .string)
        documents.append(BashHereDocument(delimiter: delimiter, stripsTabs: stripsTabs, expands: expands))
    }

    mutating func consumeDocuments() {
        for document in documents {
            guard let line = document.terminator(in: input) else {
                takeDocument(input, expands: document.expands)
                break
            }
            takeDocument(input[..<line.startIndex].dropLast(), expands: document.expands)
            let delimiter = document.stripsTabs ? line.drop(while: { $0 == "\t" }) : line
            take(delimiter, as: .string)
            input = input[line.endIndex...].dropFirst()
        }
        documents.removeAll(keepingCapacity: true)
    }
}
