//
//  BashSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct BashSyntaxGrammar: SyntaxGrammar {
    func tokens(in source: String) -> [SyntaxToken] {
        var scanner = BashScanner(input: source[...])
        return scanner.scan()
    }
}
