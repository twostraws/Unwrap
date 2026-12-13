//
//  GoIdentifierContext.swift
//  Unwrap
//

/// Pair delimiters once. A call can have several nested types between its name
/// and its arguments, and brackets in a comment or literal must never participate.
nonisolated struct GoIdentifierContext {
    private let source: String
    private let words: [Substring]
    private var pairs = [Int: Int]()
    private var groups = [(opening: Int, isLiteral: Bool)]()
    private var types = Set<Substring>()
    private var localTypes = [Int: [Substring]]()
    private var index = 0

    init(source: String, tokens: [SyntaxToken]) {
        self.source = source
        words = tokens.compactMap { Self.isTrivia($0) ? nil : source[$0.range] }
        var openings = [Int]()
        for (position, word) in words.enumerated() {
            switch word {
            case "(", "[", "{":
                openings.append(position)
            case ")", "]", "}":
                guard let start = openings.popLast() else { continue }
                guard (word == ")" && words[start] == "(") || (word == "]" && words[start] == "[")
                    || (word == "}" && words[start] == "{") else { continue }
                pairs[start] = position
                pairs[position] = start
            default:
                continue
            }
        }
    }

    private static func isTrivia(_ token: SyntaxToken) -> Bool {
        token.kind == .comment || token.kind == .documentationComment || token.kind == .directive
    }

    private func text(_ position: Int) -> Substring {
        words.indices.contains(position) ? words[position] : ""
    }

    private func startsLine(_ position: Int) -> Bool {
        guard position > 0, position < words.count else { return true }
        return source[words[position - 1].endIndex..<words[position].startIndex].contains(where: \.isNewline)
    }

    mutating func kind(for token: SyntaxToken) -> SyntaxTokenKind? {
        if Self.isTrivia(token) { return token.kind }
        defer { index += 1 }
        switch token.kind {
        case .plain:
            switch text(index) {
            case "(", "[":
                groups.append((index, false))
            case "{":
                groups.append((index, isCompositeLiteral(index)))
            case ")", "]", "}":
                if let group = groups.popLast(), let locals = localTypes.removeValue(forKey: group.opening) {
                    types.subtract(locals)
                }
            default: break
            }
            return nil
        case .identifier, .className, .property, .function, .builtin, .boolean:
            return identifierKind(token.kind)
        default:
            return token.kind
        }
    }

    private mutating func identifierKind(_ fallback: SyntaxTokenKind) -> SyntaxTokenKind {
        let name = text(index)
        let previous = text(index - 1)
        let next = text(index + 1)
        let group = groups.last?.opening ?? -1
        let container = text(group - 1)
        let startsDeclaration = previous == "(" || previous == ";" || startsLine(index)
        let declaration = text(group) == "(" && startsDeclaration ? container : previous

        if declaration == "type" {
            let scope = text(group) == "(" ? groups.dropLast().last : groups.last
            if types.insert(name).inserted, let scope {
                localTypes[scope.opening, default: []].append(name)
            }
            return .className
        }
        if previous == "func" || previous == ")" && isReceiver(pairs[index - 1]) { return .function }
        if ["const", "var", "package", "import"].contains(declaration) || next == ":=" { return .identifier }
        if isReceiver(group) {
            return index == group + 1 && next != ")" && next != "[" ? .identifier : .className
        }

        if text(group) == "{" {
            if container == "struct", previous == "{" || previous == "," || startsDeclaration,
               isFieldDeclaration() {
                return .property
            }
            if next == ":", previous == "{" || previous == ",", groups.last?.isLiteral == true { return .property }
        }

        let call = (next == "(" || isGenericCall()) && !startsLine(index + 1)
        if previous == "." {
            if call { return .function }
            return isQualifiedType(in: group) ? .className : .property
        }
        if call, container == "interface" { return .function }
        if fallback == .builtin || fallback == .boolean { return fallback }
        if types.contains(name) { return .className }
        if call { return .function }
        if next == "{", isCompositeLiteral(index + 1) { return .className }
        if fallback == .function { return name.first?.isUppercase == true ? .className : .identifier }
        return fallback
    }

    private func isReceiver(_ opening: Int?) -> Bool {
        guard let opening, text(opening) == "(", text(opening - 1) == "func", let closing = pairs[opening] else { return false }
        let method = text(closing + 1).first
        return text(closing + 2) == "(" && (method?.isLetter == true || method == "_")
    }

    private func isFieldDeclaration() -> Bool {
        guard !startsLine(index + 1) else { return false }
        let next = text(index + 1)
        // An embedded Box[T] ends at the bracket, whereas Items [32]byte has an element type.
        if next == "[", let end = pairs[index + 1] {
            let following = text(end + 1)
            return !startsLine(end + 1) && following != ";" && following != "}"
                && following.first != "`" && following.first != "\""
        }
        return [",", "*", "[", "<-", "("].contains(next) || next.first?.isLetter == true || next.first == "_"
    }

    private func isGenericCall() -> Bool {
        guard text(index + 1) == "[", let end = pairs[index + 1], text(end + 1) == "(",
              !startsLine(end + 1) else { return false }
        // A single value index followed by a call, e.g. handlers[i](r), looks similar.
        let first = text(index + 2)
        return first.first?.isUppercase == true || types.contains(first) || GoSyntaxGrammar.builtinTypes.contains(String(first))
            || ["*", "[", "<-", "(", "map", "chan", "func", "interface", "struct"].contains(first)
            || text(index + 3) == "." || text(index + 3) == ","
    }

    private func isCompositeLiteral(_ opening: Int) -> Bool {
        var base = opening - 1
        // Nested elements of []Point{{X: 1}, {X: 2}} can omit the type.
        if text(base) == "{" || text(base) == "," { return groups.last?.isLiteral == true }
        if text(base) == "}", let start = pairs[base] { return text(start - 1) == "struct" }
        if text(base) == "]", let start = pairs[base] { base = start - 1 }
        guard text(base).first?.isLetter == true || text(base).first == "_" else { return false }
        if text(base - 1) == "." { base -= 2 }
        if text(base - 1) == "]", let key = pairs[base - 1], text(key - 1) == "map" { return false }
        return startsLine(base) || ["=", ":=", "return", "&", "]", "(", ",", ":", "{"].contains(text(base - 1))
    }

    private func isQualifiedType(in group: Int) -> Bool {
        guard text(index).first?.isUppercase == true else { return false }
        let beforePackage = text(index - 3)
        let end = text(index + 1) == "[" ? pairs[index + 1] ?? index : index
        if text(end + 1) == "{", isCompositeLiteral(end + 1) { return true }
        let container = text(group - 1)
        if text(group) == "[" {
            if container == "map" { return true }
            if let close = pairs[group], ["(", "{"].contains(text(close + 1)) { return true }
        }
        if text(group) == "(" {
            if container == "." || container == "new" || container == "make" && group == index - 3 { return true }
            if container == ")", let parameters = pairs[group - 1], isParameterList(parameters) { return true }
        }
        if text(group) == "{", container == "struct" || container == "interface" { return true }
        if beforePackage == "=", text(index - 5) == "type" { return true }
        if beforePackage == "*" { return isPointerType(in: group) }
        if ["]", ")", "...", "chan", "~", "_"].contains(beforePackage) { return true }
        // In a declaration such as 'ctx context.Context', the qualifier follows a name.
        return beforePackage.first?.isLetter == true && !startsLine(index - 2)
            && !["return", "if", "for", "switch", "case", "range"].contains(beforePackage)
    }

    /// In "width * r.Height" the star multiplies two values. Only infer a
    /// pointer to a qualified type when the surrounding syntax calls for a type.
    private func isPointerType(in group: Int) -> Bool {
        var star = index - 3
        while text(star - 1) == "*" { star -= 1 }

        let container = text(group - 1)
        if text(group) == "(" {
            if isParameterList(group) { return true }
            if let outer = groups.dropLast().last, text(outer.opening - 1) == "interface" { return true }
            // A conversion or method expression such as (*geometry.Point).Scale.
            if star == group + 1, let close = pairs[group], ["(", "."].contains(text(close + 1)) { return true }
        } else if text(group) == "[" {
            if ["type", "func"].contains(text(group - 2)) { return true }
            if container.first?.isUppercase == true || types.contains(container), ["[", ","].contains(text(star - 1)) {
                return true
            }
        }

        var name = star - 1
        // Peel off dimensions in declarations such as var grid [2][3]*pkg.Cell.
        while text(name) == "]", let opening = pairs[name] {
            if opening + 1 == name || text(opening - 1) == "map" { return true }
            name = opening - 1
        }
        switch text(name) {
        case "chan", "...", "~": return true
        case "=": return text(name - 2) == "type" || container == "type"
        case ")": return pairs[name].map(isParameterList) == true
        default:
            break
        }

        // Several variables can share one pointer type.
        while text(name - 1) == "," { name -= 2 }
        if container == "var" || container == "type" {
            return name == group + 1 || text(name - 1) == ";" || startsLine(name)
        }
        return ["var", "type"].contains(text(name - 1))
    }

    private func isParameterList(_ opening: Int) -> Bool {
        var name = opening - 1
        if text(name) == "]", let parameters = pairs[name] { name = parameters - 1 }
        if text(name) == "func" || text(name - 1) == "func" { return true }
        return text(name - 1) == ")" && isReceiver(pairs[name - 1])
    }
}
