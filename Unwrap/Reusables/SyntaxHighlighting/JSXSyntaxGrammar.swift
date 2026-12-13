//
//  JSXSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct JSXSyntaxGrammar: SyntaxGrammar {
    func tokens(in source: String) -> [SyntaxToken] {
        var jsx = JSXScanner()
        let tokens = JavaScriptSyntaxGrammar.scanner(language: .jsx).tokens(
            in: source,
            customToken: { jsx.token($0) },
            classifyIdentifier: JavaScriptLexing.kind
        )
        return jsx.javascript.highlightingTemplates(in: tokens)
    }
}
