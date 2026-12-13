//
//  GraphQLContext.swift
//  Unwrap
//

/// GraphQL keywords are also legal names. Track the enclosing construct so a
/// colon can introduce an alias target, a type reference or an input value.
nonisolated struct GraphQLContext {
    private static let operations: Set<Substring> = ["query", "mutation", "subscription", "fragment"]
    private static let types: Set<Substring> = ["type", "input", "interface", "enum", "scalar", "union"]
    private var definition: Substring = ""
    private var previous: Substring = ""
    private var previousKind = SyntaxTokenKind.plain
    private var scopes = [(scope: GraphQLScope, closing: Substring)]()
    private var scope: GraphQLScope { scopes.last?.scope ?? .document }

    mutating func record(_ text: Substring, kind: SyntaxTokenKind) {
        if kind == .operator {
            switch text {
            case "{":
                scopes.append((braceScope, "}"))
            case "(":
                scopes.append((parenthesisScope, ")"))
            case "[":
                let startsType = (scope == .fields || scope == .definitions) && previous == ":"
                scopes.append((startsType || scope == .listType ? .listType : .listValue, "]"))
            case "}", ")", "]":
                // A closing brace can end a selection with an unfinished argument list.
                while let last = scopes.last, last.closing != "}" || text == "}" {
                    scopes.removeLast()
                    if last.closing == text { break }
                }
                if scopes.isEmpty, text == "}" { definition = "" }
            default:
                break
            }
        }
        previous = text
        previousKind = kind
    }

    private var parenthesisScope: GraphQLScope {
        if scope == .document, definition == "directive" { return .definitions }
        if previousKind == .directive { return .arguments }
        if scope == .document, Self.operations.contains(definition) { return .definitions }
        return scope == .fields ? .definitions : .arguments
    }

    private var braceScope: GraphQLScope {
        if scope == .selection { return .selection }
        guard scope == .document else { return .arguments }
        switch definition {
        case "schema": return .schema
        case "enum": return .enumeration
        case "type", "interface", "input": return .fields
        default: return .selection
        }
    }

    mutating func nameKind(_ name: Substring, followedBy next: Character?) -> SyntaxTokenKind {
        // Ignored tokens can separate a prefix from its name.
        if previous == "$" { return .variable }
        if previous == "@" { return .directive }
        if previous == "..." { return name == "on" ? .keyword : .function }
        if previousKind == .keyword, previous == "on" {
            return scope == .document && definition == "directive" ? .builtin : .className
        }

        switch scope {
        case .document:
            return documentName(name, followedBy: next)
        case .selection:
            if ["__typename", "__schema", "__type"].contains(name) { return .builtin }
            return next == "(" ? .function : .property
        case .schema:
            return previous == ":" ? .className : .keyword
        case .enumeration:
            return .identifier
        case .fields, .definitions:
            if previous == ":" { return .className }
            if previous == "=" { return valueKind(name) }
            return next == "(" ? .function : .property
        case .arguments:
            return previous == ":" ? valueKind(name) : .property
        case .listValue:
            return valueKind(name)
        case .listType:
            return .className
        }
    }

    private mutating func documentName(_ name: Substring, followedBy next: Character?) -> SyntaxTokenKind {
        if previousKind == .keyword {
            if Self.operations.contains(previous) { return .function }
            if Self.types.contains(previous) || previous == "implements" { return .className }
        }
        if previous == "|" { return definition == "directive" ? .builtin : .className }
        if previous == "&" || previous == "=" { return .className }
        if Self.operations.contains(name) || Self.types.contains(name) || name == "directive" || name == "schema" {
            definition = name
            return .keyword
        }
        if ["extend", "implements", "on", "repeatable"].contains(name) { return .keyword }
        if next == "(" { return .function }
        if name.first?.isUppercase == true { return .className }
        return valueKind(name)
    }

    private func valueKind(_ name: Substring) -> SyntaxTokenKind {
        switch name {
        case "true", "false": .boolean
        case "null": .keyword
        default: .identifier
        }
    }
}
