//
//  JavaScriptLexing.swift
//  Unwrap
//

/// Shared by JavaScript, TypeScript and their JSX variants.
nonisolated struct JavaScriptLexing {
    typealias Context = GenericNativeScanner.Context
    static let operandKeywords: Set<Substring> = [
        "await", "case", "default", "delete", "do", "else", "in", "instanceof",
        "new", "of", "return", "throw", "typeof", "void", "yield"
    ]

    // The scanner leaves punctuation uncolored. Remember where a delimiter
    // permits an operand, and distinguish control headers from function calls.
    private var punctuation: (index: String.Index, expectsOperand: Bool)?
    private var controlHeaders = [(isControl: Bool, isSwitch: Bool)]()
    private var bracketDepth = 0
    private var switchHeaderEnd: String.Index?
    private var statementBlocks = [(isStatement: Bool, isSwitch: Bool, memberDepth: Int?)]()
    var inSwitchBody: Bool { statementBlocks.last?.isSwitch == true }

    // A comma in a nested parameter list or tuple belongs to that group.
    // Closing it restores the surrounding object's member context.
    var inMemberList: Bool { statementBlocks.last?.memberDepth == controlHeaders.count + bracketDepth }

    // A function's parameter list may contain object patterns or even another
    // function. Resume the pending body only at the original parenthesis depth.
    private var pendingBodies = [Int: Bool]()
    var substitutionBraces = [Int]()
    var templateDelimiters = [(token: SyntaxToken, depthAfter: Int)]()

    mutating func specialToken(_ context: Context) -> SyntaxToken? {
        let source = context.source
        let index = context.index
        let next = source.index(after: index)
        let previousEnd = context.previous?.range.upperBound ?? source.startIndex

        // Both a function body and an object return type can follow an arrow.
        // A variable declaration identifies a statement block unambiguously.
        if let keyword = context.declarationKeyword, ["let", "var", "const"].contains(keyword), inMemberList,
           context.scanner.isIdentifierStart(source[index]) || source[index] == "{" || source[index] == "[" {
            statementBlocks[statementBlocks.count - 1].memberDepth = nil
        }

        switch source[index] {
        case "(":
            let followsKeyword = context.previous?.kind == .keyword && (punctuation?.index ?? source.startIndex) < previousEnd
            let forAwait = context.previousText == "await" && context.beforePreviousText == "for"
            let isControl = followsKeyword && (forAwait || ["if", "for", "while", "with"].contains(context.previousText))
            controlHeaders.append((isControl, followsKeyword && context.previousText == "switch"))
            punctuation = (index, true)
        case ")":
            pendingBodies[controlHeaders.count] = nil
            let header = controlHeaders.popLast()
            switchHeaderEnd = header?.isSwitch == true ? index : nil
            punctuation = (index, header?.isControl ?? false)
        case "[", ",", ";":
            if source[index] == "[" { bracketDepth += 1 }
            if source[index] == ";" { pendingBodies[controlHeaders.count] = nil }
            punctuation = (index, true)
        case "]":
            bracketDepth = max(0, bracketDepth - 1)
            punctuation = (index, false)
        case "{":
            let followsHeader = punctuation.map { $0.index >= previousEnd && source[$0.index] == ")" } ?? false
            let followsKeyword = ["catch", "do", "else", "finally", "try"].contains(context.declarationKeyword ?? "")
            let declaration = pendingBodies.removeValue(forKey: controlHeaders.count)
            let isStatement = declaration ?? (context.previous == nil || followsHeader || followsKeyword)
            let memberDepth = followsHeader || followsKeyword ? nil : controlHeaders.count + bracketDepth
            statementBlocks.append((isStatement, followsHeader && switchHeaderEnd == punctuation?.index, memberDepth))
            punctuation = (index, true)
        case "}":
            if substitutionBraces.last == context.braceDepth {
                return templateSegment(context)
            }
            punctuation = (index, statementBlocks.popLast()?.isStatement ?? false)
        case "!" where context.language == .typescript || context.language == .tsx:
            if !expectsOperand(context), source[next...].first != "=" {
                // A postfix non-null assertion still ends an expression.
                punctuation = (index, false)
            }
        case "/":
            guard source[next...].first != "/", source[next...].first != "*", expectsOperand(context) else { return nil }
            return context.token(.regex, to: Self.regexEnd(in: source, from: index))
        case "`":
            return templateSegment(context)
        case "#":
            if index == source.startIndex, source[next...].first == "!" {
                return context.token(.comment, to: source.firstIndex(where: \.isECMAScriptLineTerminator) ?? source.endIndex)
            }
            return identifier(context, from: next)
        case "?" where source[next...].first == ".":
            // In a?.5:b the decimal belongs to the ternary expression.
            if let digit = source[source.index(after: next)...].first, digit.isASCII, digit.isNumber {
                return context.token(.operator, to: next)
            }
        default:
            return identifier(context, from: index)
        }
        return nil
    }

    mutating func beginDefinition(_ context: Context, after keyword: String.Index) {
        guard context.previousText != ".", context.previousText != "?." else { return }
        let next = context.nextCodeIndex(after: keyword)
        guard next < context.source.endIndex else { return }
        let character = context.source[next]
        guard context.scanner.isIdentifierStart(character) || "({*<\\".contains(character) else { return }

        let previousEnd = context.previous?.range.upperBound ?? context.source.startIndex
        let afterStatement = punctuation.map { $0.index >= previousEnd && "{;}".contains(context.source[$0.index]) } ?? false
        pendingBodies[controlHeaders.count] = context.previous == nil || afterStatement || !expectsOperand(context)
    }

    func expectsOperand(_ context: Context) -> Bool {
        guard let previous = context.previous else { return punctuation?.expectsOperand ?? true }
        if let punctuation, punctuation.index >= previous.range.lowerBound {
            return punctuation.expectsOperand
        }

        switch previous.kind {
        case .keyword:
            return Self.operandKeywords.contains(context.previousText)
        case .operator:
            return !["++", "--", ".", "?."].contains(context.previousText)
        case .string:
            // A template segment ending in ${ starts an expression, including
            // a regular expression or a JSX element.
            return templateDelimiters.last?.token.range.upperBound == previous.range.upperBound
        default:
            return false
        }
    }

    static func kind(_ context: Context, _ word: Substring, _ fallback: SyntaxTokenKind) -> SyntaxTokenKind {
        let tail = context.source[word.endIndex...].drop(while: \.isWhitespace)
        let next = tail.first
        let called = next == "(" || next == "`" || tail.hasPrefix("?.(")
        let previous = context.previousText
        if previous == "." || previous == "?.", context.separator == nil {
            return called ? .function : .property
        }
        if called, fallback == .identifier { return .function }
        if previous == "...", fallback == .property {
            return .identifier
        }
        if context.braceDepth > 0, next == ":" {
            let preceding = context.separator
            let typed = context.language == .typescript || context.language == .tsx
            if preceding == "{" || preceding == "," && !typed {
                return .property
            }
        }
        if context.previous?.kind == .keyword {
            if previous == "new", fallback == .function {
                return .className
            }
            if ["let", "var", "const"].contains(previous), ["get", "set", "async", "as", "of", "from"].contains(word) {
                return .identifier
            }
        }
        if word == "get" || word == "set" {
            if called { return .function }
            if let next, next.isLetter || "_$[#".contains(next) { return .keyword }
            return .identifier
        }
        if word == "from" {
            // Only a quoted module specifier makes this an import/export clause.
            let index = context.nextCodeIndex(after: word.endIndex)
            if let quote = context.source[index...].first, quote == "'" || quote == "\"" { return .keyword }
            return called ? .function : .identifier
        }
        if word == "of" {
            // A for-of separator follows a binding or a destructuring pattern.
            let preceding = context.separator
            if preceding == "}" || preceding == "]" { return .keyword }
            if preceding == nil, let previous = context.previous,
               [.identifier, .className, .property, .builtin].contains(previous.kind) {
                return .keyword
            }
            return called ? .function : .identifier
        }

        return fallback
    }
}
