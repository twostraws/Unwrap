//
//  GenericNativeScanner+Numbers.swift
//  Unwrap
//

nonisolated extension GenericNativeScanner {
    private var language: SyntaxLanguage { configuration.language }

    func isFractionBeginning(in source: String, at index: String.Index) -> Bool {
        guard source[index] == ".", language != .rust else { return false }
        let next = source.index(after: index)
        return next < source.endIndex && source[next].isASCII && source[next].isNumber
    }

    func endOfNumber(in source: String, from start: String.Index, isTupleIndex: Bool = false) -> String.Index {
        var index = start
        let radix = radix(in: source, index: &index)
        consumeDigits(in: source, index: &index, radix: radix)

        if isTupleIndex { return index }

        let hexFloat = radix == 16 && [.c, .cpp, .objectiveC, .java, .go, .lua].contains(language)
        if radix == 10 || hexFloat {
            if index < source.endIndex, source[index] == "." {
                let next = source.index(after: index)
                let following = next < source.endIndex ? source[next] : nil

                if following.map({ isDigit($0, radix: radix) }) == true || acceptsTrailingDot(before: following) {
                    index = next
                    consumeDigits(in: source, index: &index, radix: radix)
                }
            }

            if index < source.endIndex, (hexFloat ? "pP" : "eE").contains(source[index]) {
                var candidate = source.index(after: index)
                if candidate < source.endIndex, "+-".contains(source[candidate]) {
                    source.formIndex(after: &candidate)
                }
                if candidate < source.endIndex, isDigit(source[candidate], radix: 10) {
                    consumeDigits(in: source, index: &candidate, radix: 10)
                    index = candidate
                }
            }
        }
        return endOfSuffix(in: source, from: index, radix: radix)
    }

    private func acceptsTrailingDot(before next: Character?) -> Bool {
        switch language {
        case .javascript, .typescript, .jsx, .tsx, .python:
            // A second dot starts the member access in 1..toString().
            true
        case .rust:
            next != "." && next != "_" && next?.isLetter != true
        case .c, .cpp, .objectiveC, .go, .lua, .java, .php, .sql:
            next != "."
        default:
            false
        }
    }

    private func radix(in source: String, index: inout String.Index) -> Int {
        guard source[index] == "0", language != .css else { return 10 }
        let following = source.index(after: index)
        guard following < source.endIndex else { return 10 }

        let radix: Int
        switch source[following] {
        case "x", "X": radix = 16
        case "b", "B": radix = 2
        case "o", "O": radix = 8
        case "d", "D":
            guard language == .ruby else { return 10 }
            radix = 10
        default: return 10
        }
        index = source.index(after: following)
        return radix
    }

    private func isDigit(_ character: Character, radix: Int) -> Bool {
        guard character.isASCII else { return false }
        if radix == 16 { return character.isHexDigit }
        return character.wholeNumberValue.map { $0 < radix } == true
    }

    private func consumeDigits(in source: String, index: inout String.Index, radix: Int) {
        let apostrophe = language == .c || language == .objectiveC || language == .cpp
        while index < source.endIndex {
            let character = source[index]
            if isDigit(character, radix: radix) {
                source.formIndex(after: &index)
            } else if apostrophe ? character == "'" : character == "_" {
                var next = source.index(after: index)
                if language == .java || language == .dart {
                    while next < source.endIndex, source[next] == "_" {
                        source.formIndex(after: &next)
                    }
                }

                guard next < source.endIndex, isDigit(source[next], radix: radix) else { return }
                index = next
            } else {
                return
            }
        }
    }

    // A suffix is a complete word. Accepting a matching prefix would eat the
    // start of the following identifier, or a partial keyword during typing.
    private func endOfSuffix(in source: String, from start: String.Index, radix: Int) -> String.Index {
        guard start < source.endIndex else { return start }
        if language == .css, source[start] == "%" { return source.index(after: start) }
        guard source[start].isLetter || source[start] == "_" else { return start }

        var end = start
        while end < source.endIndex, source[end].isLetter || source[end].isNumber || source[end] == "_" {
            source.formIndex(after: &end)
        }
        let suffix = source[start..<end]
        let accepts: Bool
        switch language {
        case .css, .cpp:
            // CSS dimensions and C++ user-defined literal suffixes are extensible.
            accepts = true
        case .c, .objectiveC:
            accepts = ["u", "l", "ul", "lu", "ll", "ull", "llu", "wb", "uwb", "wbu", "f", "df", "dd", "dl", "i", "j"].contains(suffix.lowercased())
        case .java, .scala:
            accepts = ["f", "d", "l"].contains(suffix.lowercased())
        case .kotlin:
            accepts = ["f", "F", "L", "u", "U", "uL", "UL"].contains(suffix)
        case .cSharp:
            accepts = ["u", "l", "ul", "lu", "f", "d", "m"].contains(suffix.lowercased())
        case .python:
            accepts = radix == 10 && (suffix == "j" || suffix == "J")
        case .ruby:
            accepts = ["r", "i", "ri"].contains(suffix)
        case .go:
            accepts = suffix == "i"
        case .javascript, .jsx, .typescript, .tsx:
            accepts = suffix == "n"
        case .rust:
            let type = suffix.first == "_" ? suffix.dropFirst() : suffix
            accepts = ["i8", "i16", "i32", "i64", "i128", "isize", "u8", "u16", "u32", "u64", "u128", "usize", "f32", "f64"].contains(type)
        case .powershell:
            var type = suffix.lowercased()[...]
            if ["kb", "mb", "gb", "tb", "pb"].contains(type.suffix(2)) {
                type = type.dropLast(2)
            }
            accepts = ["", "y", "uy", "s", "us", "l", "ul", "u", "n", "d"].contains(type)
        default:
            accepts = false
        }
        return accepts ? end : start
    }
}
