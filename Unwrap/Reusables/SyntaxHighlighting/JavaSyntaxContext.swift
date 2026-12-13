//
//  JavaSyntaxContext.swift
//  Unwrap
//

/// Java's contextual keywords also occur as ordinary names, including method names.
/// Keep this state local to one highlighting pass, outside comments and literals.
nonisolated struct JavaSyntaxContext {
    typealias Context = GenericNativeScanner.Context

    private var typeIntroducer: Substring?
    private var argumentDepth = 0
    private var isGenericReference = false
    private var isModule = false

    private static let typeArgumentPrefixes: Set<Substring> = [
        ".", "::", "new", "public", "protected", "private", "static", "final", "abstract",
        "default", "strictfp", "synchronized", "native"
    ]

    static func startsName(_ character: Character) -> Bool {
        character.isLetter || character == "_" || character == "$"
    }

    mutating func punctuation(_ context: Context) -> SyntaxToken? {
        let source = context.source
        let tail = source[context.index...]
        switch source[context.index] {
        case "n" where tail.hasPrefix("non-sealed"):
            let end = tail.dropFirst("non-sealed".count).startIndex
            guard context.endOfWord(from: end) == end else { return nil }
            if Self.precedesTypeDeclaration(context, Self.following(context, after: end)) {
                return context.token(.keyword, to: end)
            }
        case "<" where !tail.hasPrefix("<<") && !tail.hasPrefix("<="):
            if context.previous == nil || context.previous?.kind == .className || Self.typeArgumentPrefixes.contains(context.previousText) {
                argumentDepth += 1
                if context.previousText == "::" { isGenericReference = true }
            }
        case ">" where argumentDepth > 0:
            // In a type context Java lexes nested closing brackets individually.
            // Leave a shift intact if there is only one possible comparison before it.
            argumentDepth -= 1
            if argumentDepth > 0 {
                return context.token(.operator, to: source.index(after: context.index))
            }
        case "(", ")":
            argumentDepth = 0
            isGenericReference = false
            if typeIntroducer == "new" { typeIntroducer = nil }
        case "[" where argumentDepth == 0 && typeIntroducer == "new":
            typeIntroducer = nil
        case "-" where tail.hasPrefix("->"), ":" where !tail.hasPrefix("::"),
             "&" where tail.hasPrefix("&&"), "|", ";", "{", "}", "=":
            argumentDepth = 0
            isGenericReference = false
            typeIntroducer = nil
            if tail.first == "}" && context.braceDepth == 1 { isModule = false }
        default:
            break
        }
        return nil
    }

    mutating func identifier(_ context: Context, _ word: Substring, _ fallback: SyntaxTokenKind) -> SyntaxTokenKind {
        if Self.follows("::", in: context) || isGenericReference && argumentDepth == 0 {
            isGenericReference = false
            return word == "new" ? .keyword : .function
        }

        if fallback == .keyword {
            if word == "new" || word == "case" || word == "instanceof" { typeIntroducer = word }
            return fallback
        }
        guard fallback != .builtin, fallback != .boolean else { return fallback }
        if let declaration = context.declarationKeyword, context.scanner.configuration.typeDeclarationKeywords.contains(declaration) {
            return fallback
        }

        let tail = Self.following(context, after: word.endIndex)
        let kind: SyntaxTokenKind = tail.first == "(" ? .function : fallback

        if kind == .function, let typeIntroducer, typeIntroducer == "new" || word.first?.isUppercase == true {
            return .className
        }
        if Self.follows(".", in: context) {
            if context.beforePrevious?.kind == .className, kind == .className, word.allSatisfy({ !$0.isLowercase }) {
                return .property
            }
            return kind == .identifier ? .property : kind
        }

        switch word {
        case "var", "record", "permits":
            if tail.first.map(Self.startsName) == true { return .keyword }
        case "sealed":
            if Self.precedesTypeDeclaration(context, tail) { return .keyword }
        case "when" where typeIntroducer == "case" && context.previousText != "case":
            if let next = tail.first, !tail.hasPrefix("->"), !":),".contains(next) {
                typeIntroducer = nil
                return .keyword
            }
        case "yield":
            if Self.isYieldStatement(context, tail) { return .keyword }
        case "open" where context.braceDepth == 0:
            if Self.nextWord(context, tail) == "module" { return .keyword }
        case "module" where context.braceDepth == 0:
            if tail.first.map(Self.startsName) == true {
                isModule = context.previousText != "import"
                return .keyword
            }
        case "exports", "opens", "provides", "requires", "to", "transitive", "uses", "with":
            if isModule, context.braceDepth == 1, tail.first.map(Self.startsName) == true {
                return .keyword
            }
        default:
            break
        }
        return kind
    }

    private static func isYieldStatement(_ context: Context, _ tail: Substring) -> Bool {
        guard let next = tail.first, startsName(next) || next.isNumber || "'\"(+-!~.".contains(next) else { return false }
        if next == ".", tail.dropFirst().first?.isNumber != true { return false }
        if tail.hasPrefix("+=") || tail.hasPrefix("-=") { return false }
        if tail.hasPrefix("++") || tail.hasPrefix("--"), tail.dropFirst(2).drop(while: \.isWhitespace).first == ";" { return false }
        guard let previous = context.previous else { return true }
        if context.previousText == ":" || context.previousText == "else" { return true }
        let gap = context.source[previous.range.upperBound..<context.index]
        return gap.first(where: { !$0.isWhitespace }).map { "{;)}".contains($0) } == true
    }

    private static func precedesTypeDeclaration(_ context: Context, _ tail: Substring) -> Bool {
        if tail.first == "@" { return true }
        let next = nextWord(context, tail)
        return ["class", "interface", "abstract", "static", "public", "protected", "private", "strictfp"].contains(next)
    }

    private static func nextWord(_ context: Context, _ tail: Substring) -> Substring {
        tail[..<context.endOfWord(from: tail.startIndex)]
    }

    private static func follows(_ token: Substring, in context: Context) -> Bool {
        guard context.previousText == token, let previous = context.previous else { return false }
        return following(context, after: previous.range.upperBound).startIndex == context.index
    }

    private static func following(_ context: Context, after end: String.Index) -> Substring {
        let source = context.source
        var tail = source[end...].drop(while: \.isWhitespace)
        while tail.first == "/" {
            if tail.hasPrefix("/*") {
                let end = context.scanner.endOfBlockComment(.init("/*", "*/"), in: source, from: tail.startIndex)
                tail = source[end...]
            } else if tail.hasPrefix("//") {
                tail = tail.drop(while: { !$0.isNewline })
            } else {
                break
            }
            tail = tail.drop(while: \.isWhitespace)
        }
        return tail
    }
}
