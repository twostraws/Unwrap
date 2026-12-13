//
//  ObjectiveCIdentifierContext.swift
//  Unwrap
//

nonisolated struct ObjectiveCIdentifierContext {
    private static let attributes: Set<Substring> = [
        "IBAction", "IBOutlet", "IBOutletCollection", "IBInspectable", "IB_DESIGNABLE",
        "NS_ASSUME_NONNULL_BEGIN", "NS_ASSUME_NONNULL_END", "NS_DESIGNATED_INITIALIZER",
        "NS_REQUIRES_SUPER", "NS_SWIFT_NAME", "NS_UNAVAILABLE"
    ]

    private var scopes = [ObjectiveCScope]()
    private var declaration: Substring = ""
    private var lastDelimiter: String.Index?
    private var previous: Substring = ""
    private var expectedNameKind: SyntaxTokenKind?
    private var pragmaEnd: String.Index?

    mutating func record(_ context: GenericNativeScanner.Context) {
        let source = context.source
        let character = source[context.index]

        // A pragma can contain arbitrary punctuation. Resume the same
        // declaration context after its last physical line.
        if pragmaEnd == nil, context.previous?.kind == .directive,
           context.previousText.dropFirst().drop(while: \.isWhitespace) == "pragma" {
            pragmaEnd = CFamilySyntax.lineEnd(in: source, from: context.previousText.endIndex)
        }
        // The scanner skips comments and leaves punctuation unstyled. Keep the last
        // delimiter so that [items[index] count] and [obj run] both have a receiver.
        if let pragmaEnd {
            guard context.index >= pragmaEnd else { return }
            self.pragmaEnd = nil
        } else if let lastDelimiter, lastDelimiter >= (context.previous?.range.upperBound ?? source.startIndex) {
            previous = source[lastDelimiter...lastDelimiter]
        } else {
            previous = context.previousText
        }

        switch previous {
        case "@protocol" where character == "(":
            break
        case "@interface", "@implementation", "@class", "@protocol", "@property", "@dynamic", "@synthesize":
            declaration = previous
        case "@end":
            declaration = ""
        default:
            break
        }

        switch character {
        case "+", "-":
            let startsDeclaration = ["", ";", "}", "@required", "@optional"].contains(previous)
                || ["@interface", "@implementation", "@protocol"].contains(declaration)
            if scopes.isEmpty, startsDeclaration {
                declaration = source[context.index...context.index]
            }
        case "(":
            scopes.append(parenthesis(in: context))
        case "[":
            // In a subscript even a trailing cast, as in items[(int)offset],
            // belongs to the expression. It can't be a unary selector.
            let hasBase = previous == context.previousText
                && (context.previous?.kind == .identifier || context.previous?.kind == .property)
            let literalOrSubscript = hasBase || ["@", "]", "self", "super"].contains(previous)
            scopes.append(literalOrSubscript ? .expression : .message)
        case "{":
            declaration = ""
            scopes.append(.block)
        case ")", "]":
            if scopes.last != .block {
                switch scopes.popLast() {
                case .returnType: expectedNameKind = .function
                case .parameterType: expectedNameKind = .identifier
                default: expectedNameKind = nil
                }
            }
        case ";", "}":
            declaration = ""
            expectedNameKind = nil
            // Recover from unfinished messages without dropping a surrounding block's caller.
            while !scopes.isEmpty, scopes.last != .block { scopes.removeLast() }
            if character == "}" { _ = scopes.popLast() }
        case "?" where scopes.last == .arguments || scopes.last == .message || scopes.last == .conditional:
            scopes.append(.conditional)
        case ":":
            if scopes.last == .conditional {
                scopes.removeLast()
            } else if scopes.last == .message {
                scopes[scopes.count - 1] = .arguments
            }
        default:
            break
        }

        if "()[]{};,".contains(character) { lastDelimiter = context.index }
    }

    private func parenthesis(in context: GenericNativeScanner.Context) -> ObjectiveCScope {
        switch previous {
        case "@selector": return .selector
        case "@property": return .attributes
        case "@protocol": return .typeName
        case "for": return .enumeration
        default: break
        }
        if isMethod, scopes.isEmpty {
            if previous == declaration { return .returnType }
            if previous == ":" { return .parameterType }
        }
        if ["@interface", "@implementation"].contains(context.beforePreviousText) {
            return .typeName
        }
        return .expression
    }

    private var isMethod: Bool {
        declaration == "-" || declaration == "+"
    }

    mutating func kind(
        for word: Substring,
        in context: GenericNativeScanner.Context,
        default kind: SyntaxTokenKind
    ) -> SyntaxTokenKind {
        if pragmaEnd != nil { return kind }
        let next = CFamilySyntax.nextSignificantCharacter(in: context.source, after: word.endIndex)
        if previous == "." || previous == "->" { return next == "(" ? .function : .property }

        switch scopes.last {
        case .selector:
            return .selector
        case .attributes:
            return previous == "=" ? .selector : .attribute
        case .typeName:
            return .className
        case .expression where declaration == "@property" && previous == "^" && next == ")":
            return .property
        case .enumeration where word == "in":
            return .keyword
        case .parameterType, .returnType:
            if ["in", "out", "inout", "bycopy", "byref", "oneway", "nullable", "nonnull", "null_unspecified"].contains(word) {
                return .keyword
            }
        case .message, .arguments:
            let unary = scopes.last == .message && next == "]"
            if unary || next == ":", followsExpression(in: context) { return .function }
        case nil:
            if let expectedNameKind {
                self.expectedNameKind = nil
                return expectedNameKind
            }
            if isMethod, next == ":" { return .function }
            switch declaration {
            case "@property" where next == ";": return .property
            case "@synthesize", "@dynamic":
                if previous == declaration || previous == "," { return .property }
            case "@class", "@protocol":
                if previous == "," { return .className }
            default:
                break
            }
        default:
            break
        }

        return Self.attributes.contains(word) ? .attribute : kind
    }

    private func followsExpression(in context: GenericNativeScanner.Context) -> Bool {
        if ["]", ")", "}"].contains(previous) { return true }
        if ["[", "(", "{", ","].contains(previous) { return false }
        return context.previous?.kind != .operator
    }
}
