//
//  CFamilyTypedefs.swift
//  Unwrap
//

/// Remember ordinary typedefs, including aliases of anonymous records and function pointers.
/// Braces inside a record and parameters inside a prototype belong to the underlying type.
nonisolated struct CFamilyTypedefs {
    private var aliases = Set<Substring>()
    private var localAliases = [Int: [Substring]]()
    private var declarationDepth: Int?
    private var parentheses = 0
    private var hasDeclarator = false

    mutating func observe(_ context: GenericNativeScanner.Context) {
        let character = context.source[context.index]
        if character == "}", let locals = localAliases.removeValue(forKey: context.braceDepth) {
            aliases.subtract(locals)
        }

        guard declarationDepth == context.braceDepth else { return }
        switch character {
        case ";", "}": declarationDepth = nil
        case "(": parentheses += 1
        case ")": parentheses = max(0, parentheses - 1)
        case "," where parentheses == 0: hasDeclarator = false
        default: break
        }
    }

    mutating func classify(_ context: GenericNativeScanner.Context, _ word: Substring, _ kind: SyntaxTokenKind) -> SyntaxTokenKind {
        if word == "typedef" {
            declarationDepth = context.braceDepth
            parentheses = 0
            hasDeclarator = false
            return .keyword
        }

        guard kind == .identifier || kind == .function || kind == .className else { return kind }
        if aliases.contains(word) { return .className }
        guard declarationDepth == context.braceDepth, !hasDeclarator else { return kind }

        let next = CFamilySyntax.nextSignificantCharacter(in: context.source, after: word.endIndex)
        // A comma in a C++ typedef can also separate template arguments.
        let comma = next == "," && context.language != .cpp
        let function = next == "(" && kind == .function && context.previousText != "typedef"
        let ordinary = parentheses == 0 && (next == ";" || comma || next == "[" || function)
        let block = context.language == .objectiveC && context.previousText == "^"
        let pointer = parentheses == 1 && (context.previousText == "*" || block) && next == ")"
        guard ordinary || pointer else { return kind }

        // A trailing pointer parameter in the prototype can also look like *name).
        hasDeclarator = true
        remember(word, depth: context.braceDepth)
        return .className
    }

    mutating func remember(_ word: Substring, depth: Int) {
        if aliases.insert(word).inserted, depth > 0 {
            localAliases[depth, default: []].append(word)
        }
    }
}
