//
//  BashHereDocument.swift
//  Unwrap
//

/// Quoting any part of the delimiter disables all expansions in the body.
nonisolated struct BashHereDocument {
    let delimiter: String
    let stripsTabs: Bool
    let expands: Bool

    /// Command substitutions in the delimiter word remain literal, including spaces.
    static func commandWord(in rest: inout Substring, backquoted: Bool = false) -> Substring {
        let text = rest
        var depth = 0
        var quote: Character?
        while let next = rest.popFirst() {
            if next == "\\", quote != "'" {
                rest = rest.dropFirst()
            } else if backquoted {
                if next == "`" { break }
            } else if next == quote {
                quote = nil
            } else if quote == nil {
                if "'\"`".contains(next) { quote = next }
                if next == "(" { depth += 1 }
                if next == ")" {
                    depth -= 1
                    if depth == 0 { break }
                }
            }
        }
        return text[..<rest.startIndex]
    }

    /// Decode the delimiter for comparison only. The original spelling remains a string token.
    static func ansiEscape(_ escape: Character, in rest: inout Substring) -> String {
        switch escape {
        case "a": return "\u{7}"
        case "b": return "\u{8}"
        case "e", "E": return "\u{1b}"
        case "f": return "\u{c}"
        case "n": return "\n"
        case "r": return "\r"
        case "t": return "\t"
        case "v": return "\u{b}"
        case "'", "\"", "\\", "?": return String(escape)
        case "x", "u", "U":
            let limit = escape == "x" ? 2 : (escape == "u" ? 4 : 8)
            let digits = rest.prefix(limit).prefix(while: \.isHexDigit)
            if let value = UInt32(digits, radix: 16), let scalar = Unicode.Scalar(value) {
                rest = rest[digits.endIndex...]
                return String(scalar)
            }
        case "0"..."7":
            let digits = rest.prefix(2).prefix { ("0"..."7").contains($0) }
            if let value = UInt32(String(escape) + digits, radix: 8), let scalar = Unicode.Scalar(value) {
                rest = rest[digits.endIndex...]
                return String(scalar)
            }
        default: break
        }
        return "\\\(escape)"
    }

    /// An unquoted document joins continued lines before testing for the delimiter.
    /// Keep the original slice so token ranges still include any escaped newlines.
    func terminator(in input: Substring) -> Substring? {
        var rest = input
        while !rest.isEmpty {
            let start = rest.startIndex
            var line = rest.prefix { !$0.isNewline }
            var joined = ""
            while expands, line.endIndex < input.endIndex, line.reversed().prefix(while: { $0 == "\\" }).count.isMultiple(of: 2) == false {
                joined.append(contentsOf: line.dropLast())
                rest = rest[line.endIndex...].dropFirst()
                line = rest.prefix { !$0.isNewline }
            }
            if line.startIndex != start {
                joined.append(contentsOf: line)
            }
            let text = line.startIndex == start ? line : joined[...]
            let candidate = stripsTabs ? text.drop(while: { $0 == "\t" }) : text
            if candidate == delimiter { return input[start..<line.endIndex] }
            rest = rest[line.endIndex...].dropFirst()
        }
        return nil
    }
}
