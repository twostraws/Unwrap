//
//  SyntaxHighlighter.swift
//  Unwrap
//

nonisolated struct SyntaxHighlighter: Sendable {
    private let grammars: [SyntaxLanguage: any SyntaxGrammar]
    private let xmlGrammar: any SyntaxGrammar
    let registeredLanguages: Set<SyntaxLanguage>

    /// Creates a highlighter, allowing callers to replace bundled grammars or add new languages.
    init(additionalGrammars: [SyntaxLanguage: any SyntaxGrammar] = [:]) {
        let bundled: [SyntaxLanguage: any SyntaxGrammar] = [
            .bash: BashSyntaxGrammar(),
            .c: CSyntaxGrammar(),
            .cpp: CppSyntaxGrammar(),
            .cSharp: CSharpSyntaxGrammar(),
            .css: CSSSyntaxGrammar(),
            .dart: DartSyntaxGrammar(),
            .go: GoSyntaxGrammar(),
            .graphql: GraphQLSyntaxGrammar(),
            .java: JavaSyntaxGrammar(),
            .javascript: JavaScriptSyntaxGrammar(),
            .json: JSONSyntaxGrammar(),
            .jsx: JSXSyntaxGrammar(),
            .kotlin: KotlinSyntaxGrammar(),
            .lua: LuaSyntaxGrammar(),
            .markdown: MarkdownSyntaxGrammar(),
            .markup: MarkupSyntaxGrammar(),
            .objectiveC: ObjectiveCSyntaxGrammar(),
            .php: PHPSyntaxGrammar(),
            .powershell: PowerShellSyntaxGrammar(),
            .python: PythonSyntaxGrammar(),
            .ruby: RubySyntaxGrammar(),
            .rust: RustSyntaxGrammar(),
            .scala: ScalaSyntaxGrammar(),
            .sql: SQLSyntaxGrammar(),
            .swift: SwiftSyntaxGrammar(),
            .tsx: TSXSyntaxGrammar(),
            .typescript: TypeScriptSyntaxGrammar(),
            .yaml: YAMLSyntaxGrammar()
        ]

        // Only bundled scanners need delimiter separation. Callers' grammars
        // must always see exactly the source they were given.
        var registeredGrammars = additionalGrammars
        for (language, grammar) in bundled where registeredGrammars[language] == nil {
            let separatesNameMarks = [SyntaxLanguage.dart, .kotlin, .powershell].contains(language)
            registeredGrammars[language] = ScalarDelimiterGrammar(grammar, separatesNameMarks: separatesNameMarks)
        }
        xmlGrammar = additionalGrammars[.markup] ?? ScalarDelimiterGrammar(MarkupSyntaxGrammar(isXML: true))
        grammars = registeredGrammars
        registeredLanguages = Set(registeredGrammars.keys)
    }

    func highlight(_ source: String, language: SyntaxLanguage) throws -> HighlightedCode {
        guard let grammar = grammars[language] else {
            throw SyntaxHighlightingError.unsupportedLanguage(language.rawValue)
        }

        return highlight(source, language: language, using: grammar)
    }

    func highlight(_ source: String, languageIdentifier: String) throws -> HighlightedCode {
        if let bundledLanguage = SyntaxLanguage.resolve(languageIdentifier),
           let grammar = grammars[bundledLanguage] {
            // The XML alias selects XML even without a declaration. A caller's
            // replacement markup grammar still receives all of its aliases.
            if bundledLanguage == .markup, SyntaxLanguage.normalizedIdentifier(languageIdentifier) == "xml" {
                return highlight(source, language: bundledLanguage, using: xmlGrammar)
            }

            return highlight(source, language: bundledLanguage, using: grammar)
        }

        let customLanguage = SyntaxLanguage(rawValue: languageIdentifier)

        guard grammars[customLanguage] != nil else {
            throw SyntaxHighlightingError.unsupportedLanguage(languageIdentifier)
        }

        return try highlight(source, language: customLanguage)
    }

    private func highlight(_ source: String, language: SyntaxLanguage, using grammar: any SyntaxGrammar) -> HighlightedCode {
        HighlightedCode(
            source: source,
            language: language,
            tokens: normalized(grammar.tokens(in: source), for: source)
        )
    }

    private func normalized(_ tokens: [SyntaxToken], for source: String) -> [SyntaxToken] {
        // A custom grammar can return an in-bounds UTF-8 or UTF-16 offset
        // inside a scalar. Reject it before it can displace a valid token.
        // Splits between scalars of the same grapheme are intentional.
        let sortedTokens = tokens
            .filter { token in
                token.range.isEmpty == false
                    && token.range.lowerBound >= source.startIndex
                    && token.range.upperBound <= source.endIndex
                    && token.range.lowerBound.samePosition(in: source.unicodeScalars) != nil
                    && token.range.upperBound.samePosition(in: source.unicodeScalars) != nil
            }
            .sorted { first, second in
                if first.range.lowerBound == second.range.lowerBound {
                    return first.range.upperBound < second.range.upperBound
                }

                return first.range.lowerBound < second.range.lowerBound
            }

        var result = [SyntaxToken]()
        var previousUpperBound = source.startIndex

        for token in sortedTokens where token.range.lowerBound >= previousUpperBound {
            let scopes = token.scopes.isEmpty ? [token.kind.rawValue] : token.scopes
            result.append(SyntaxToken(kind: token.kind, range: token.range, scopes: scopes))
            previousUpperBound = token.range.upperBound
        }

        return result
    }
}
