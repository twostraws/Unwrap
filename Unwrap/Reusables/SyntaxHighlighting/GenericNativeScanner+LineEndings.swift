//
//  GenericNativeScanner+LineEndings.swift
//  Unwrap
//

nonisolated extension Character {
    /// Swift groups CRLF into a single character. Other Unicode separators
    /// can be ordinary literal or comment text even when isNewline is true.
    var isSourceNewline: Bool {
        self == "\n" || self == "\r" || self == "\r\n"
    }

    var isECMAScriptLineTerminator: Bool {
        isSourceNewline || self == "\u{2028}" || self == "\u{2029}"
    }
}

nonisolated extension GenericNativeScanner {
    func endsLineComment(_ character: Character) -> Bool {
        guard character.isNewline else { return false }
        switch configuration.language {
        case .javascript, .typescript, .jsx, .tsx: return character.isECMAScriptLineTerminator
        case .python, .kotlin, .dart: return character.isSourceNewline
        default: return true
        }
    }

    func endsSingleLineString(_ character: Character) -> Bool {
        guard character.isNewline else { return false }
        switch configuration.language {
        case .javascript, .typescript, .jsx, .tsx: return character.isSourceNewline
        default: return true
        }
    }
}
