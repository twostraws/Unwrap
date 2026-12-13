//
//  MarkupSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct MarkupSyntaxGrammar: SyntaxGrammar {
    private let isXML: Bool

    init(isXML: Bool = false) {
        self.isXML = isXML
    }

    func tokens(in source: String) -> [SyntaxToken] {
        var scanner = MarkupScanner(source, isXML: isXML)
        return scanner.scan()
    }
}
