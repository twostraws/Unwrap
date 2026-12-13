//
//  JavaScriptSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct JavaScriptSyntaxGrammar: SyntaxGrammar {
    static let keywords: Set<String> = [
        "as", "async", "await", "break", "case", "catch", "class", "const",
        "continue", "debugger", "default", "delete", "do", "else", "export",
        "extends", "finally", "for", "from", "function", "get", "if", "import",
        "in", "instanceof", "let", "new", "null", "of", "return", "set", "static",
        "super", "switch", "this", "throw", "try", "typeof", "var", "void", "while",
        "with", "yield"
    ]

    static let builtins: Set<String> = [
        "AggregateError", "Array", "ArrayBuffer", "Atomics", "BigInt", "BigInt64Array",
        "BigUint64Array", "Boolean", "DataView", "Date", "Error", "EvalError", "FinalizationRegistry",
        "Float16Array", "Float32Array", "Float64Array", "Function", "Infinity", "Int8Array",
        "Int16Array", "Int32Array", "Intl", "JSON", "Map", "Math", "NaN", "Number", "Object",
        "Promise", "Proxy", "RangeError", "ReferenceError", "Reflect", "RegExp", "Set",
        "SharedArrayBuffer", "String", "Symbol", "SyntaxError", "TypeError", "URIError",
        "Uint8Array", "Uint8ClampedArray", "Uint16Array", "Uint32Array", "WeakMap", "WeakRef",
        "WeakSet", "WebAssembly", "console", "decodeURI", "decodeURIComponent", "encodeURI",
        "encodeURIComponent", "eval", "globalThis", "isFinite", "isNaN", "parseFloat", "parseInt",
        "undefined"
    ]

    static func scanner(language: SyntaxLanguage = .javascript) -> GenericNativeScanner {
        GenericNativeScanner(
            configuration: .init(
                language: language,
                keywords: keywords,
                builtins: builtins,
                typeDeclarationKeywords: ["class"],
                functionDeclarationKeywords: ["function"],
                lineCommentMarkers: ["//"],
                blockComments: GenericNativeScanner.cStyleBlockComments,
                stringDelimiters: GenericNativeScanner.cStyleStrings,
                operators: GenericNativeScanner.cStyleOperators,
                additionalIdentifierStartCharacters: ["$"],
                classifiesCapitalizedIdentifiersAsClasses: true
            )
        )
    }

    func tokens(in source: String) -> [SyntaxToken] {
        var javascript = JavaScriptLexing()
        let tokens = Self.scanner().tokens(
            in: source,
            customToken: { javascript.specialToken($0) },
            classifyIdentifier: JavaScriptLexing.kind
        )
        return javascript.highlightingTemplates(in: tokens)
    }
}
