//
//  TSXSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct TSXSyntaxGrammar: SyntaxGrammar {
    func tokens(in source: String) -> [SyntaxToken] {
        var jsx = JSXScanner()
        var typeArgumentDepth = 0
        let tokens = TypeScriptSyntaxGrammar.scanner(language: .tsx).tokens(
            in: source,
            customToken: { context in
                // In <List<Array<T>>> only the final > ends the opening tag.
                // Consume angle brackets individually here, preserving shifts in expressions.
                let character = source[context.index]
                let startsArguments = character == "<" && jsx.isReadingTag && context.previous?.kind == .tag
                if startsArguments || typeArgumentDepth > 0 {
                    switch character {
                    case "<", ">":
                        typeArgumentDepth += character == "<" ? 1 : -1
                        return context.token(.operator, to: source.index(after: context.index))
                    case "/" where source[context.index...].hasPrefix("/>"):
                        // Recover at the end of a tag with an unfinished type argument.
                        typeArgumentDepth = 0
                    default:
                        return jsx.javascript.specialToken(context)
                    }
                }
                return jsx.token(context, isGeneric: Self.isTypeParameterList)
            },
            classifyIdentifier: { TypeScriptSyntaxGrammar.kind($0, $1, $2, inMemberList: jsx.javascript.inMemberList) }
        )
        return jsx.javascript.highlightingTemplates(in: tokens)
    }

    /// At an expression boundary a generic arrow and a JSX element can both start with <T.
    private static func isTypeParameterList(_ context: GenericNativeScanner.Context) -> Bool {
        let source = context.source
        let start = context.nextCodeIndex(after: source.index(after: context.index))
        let nameEnd = context.endOfWord(from: start)
        guard nameEnd > start else { return false }
        let tail = source[nameEnd...].drop(while: \.isWhitespace)
        if tail.first == "," || tail.first == "=" { return true }

        let keywordEnd = context.endOfWord(from: tail.startIndex)
        let hasConstraint = source[tail.startIndex..<keywordEnd] == "extends"
        if hasConstraint {
            // 'extends' can also name a JSX property, as in <Panel extends={theme} />.
            let next = context.nextNonWhitespace(after: keywordEnd)
            if next == "=" || next == ">" { return false }
        }

        let end: String.Index
        if tail.first == ">" {
            end = source.index(after: tail.startIndex)
        } else {
            let hasComment = tail.hasPrefix("/*") || tail.hasPrefix("//")
            guard hasConstraint || hasComment || source[start..<nameEnd] == "const" else { return false }
            guard let close = TypeScriptSyntaxGrammar.endOfTypeArguments(in: source, from: context.index) else {
                return hasConstraint
            }
            if source[..<close].hasSuffix("/>") { return false }
            end = close
        }

        let parameters = source[end...].drop(while: \.isWhitespace)
        if hasConstraint {
            return parameters.isEmpty || parameters.first == "(" || parameters.hasPrefix("/*") || parameters.hasPrefix("//")
        }

        // A single parameter is legal in a type signature. Require evidence of
        // a signature to avoid interpreting <Note>(optional): ...</Note> as one.
        guard let parameterEnd = TypeScriptSyntaxGrammar.endOfGroup(
            in: source, from: parameters.startIndex, opening: "(", closing: ")"
        ) else { return false }
        let result = source[parameterEnd...].drop(while: \.isWhitespace)
        let arguments = parameters[..<parameterEnd]
        guard result.hasPrefix("=>") || result.first == ":" && (arguments == "()" || arguments.contains(":")) else {
            return false
        }
        // A closing element in the same expression resolves a bare <Name>
        // followed by text that happens to look like a function signature.
        if tail.first == ">" {
            let name = source[start..<nameEnd]
            // A semicolon may be literal child text. Stop at the next opener
            // of the same name so a later element cannot capture a type alias.
            let expression = result.prefix(1_024)
            if let close = expression.firstRange(of: "</\(name)"),
               expression[close.upperBound...].first(where: { !$0.isWhitespace }) == ">",
               !expression[..<close.lowerBound].contains("<\(name)>") {
                return false
            }
        }
        return true
    }
}
