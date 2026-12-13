//
//  HTMLSyntaxRenderer.swift
//  Unwrap
//

import Foundation

nonisolated struct HTMLSyntaxRenderer: SyntaxRenderer {
    /// Returns a code block with semantic classes. Link the result of
    /// stylesheet(for:) once on the page containing the blocks.
    func render(
        _ highlightedCode: HighlightedCode,
        theme: SyntaxTheme,
        variant: SyntaxThemeVariant,
        options: SyntaxRenderingOptions = SyntaxRenderingOptions()
    ) -> String {
        let source = highlightedCode.source
        let language = highlightedCode.language.rawValue
        let sourceScope = "source.\(language)"
        let languageClass = language.unicodeScalars.split { $0.properties.isWhitespace }
            .map(String.init).joined(separator: "-")

        // A horizontal scroller must be reachable without a mouse.
        let layout = options.lineWrapping.allowsWrapping
            ? #"class="unwrap-code unwrap-wrap""#
            : #"class="unwrap-code" tabindex="0""#
        var html = "<pre \(layout) data-theme=\"\(escape(theme.id))\" data-variant=\"\(variant.rawValue)\">"
        html += "<code class=\"language-\(escape(languageClass))\">"
        var cursor = source.startIndex

        for token in highlightedCode.tokens where token.range.lowerBound >= cursor {
            html += escape(source[cursor..<token.range.lowerBound])
            html += "<span class=\"token \(token.kind.rawValue)\"\(contextAttribute(for: token, sourceScope: sourceScope))>"
            html += escape(source[token.range])
            html += "</span>"
            cursor = token.range.upperBound
        }

        html += escape(source[cursor...])
        html += "</code></pre>"
        return html
    }

    // The code and span classes already identify the outer language and token kind.
    // Keep just the intervening contexts in order, including nested interpolations.
    private func contextAttribute(for token: SyntaxToken, sourceScope: String) -> String {
        var scopes = token.scopes[...]
        if scopes.first == sourceScope {
            scopes = scopes.dropFirst()
        }
        if scopes.last == token.kind.rawValue {
            scopes = scopes.dropLast()
        }
        guard !scopes.isEmpty else { return "" }
        return " data-scope=\"\(escape(scopes.joined(separator: " ")))\""
    }

    /// Shared CSS for both variants of each theme and both line-wrapping modes.
    func stylesheet(for themes: [SyntaxTheme] = SyntaxTheme.builtIn) -> String {
        var rules = [
            "pre.unwrap-code { margin: 0; box-sizing: border-box; -webkit-hyphens: none; hyphens: none; }",
            "pre.unwrap-code:not(.unwrap-wrap) { white-space: pre; overflow-x: auto; }",
            "pre.unwrap-code.unwrap-wrap { white-space: pre-wrap; overflow-wrap: anywhere; }",
            "pre.unwrap-code > code { background: transparent; color: inherit; white-space: inherit; }"
        ]

        for theme in themes {
            let id = cssString(theme.id)
            for variant in SyntaxThemeVariant.allCases {
                let palette = theme.palette(for: variant)
                let selector = "pre.unwrap-code[data-theme=\"\(id)\"][data-variant=\"\(variant.rawValue)\"]"
                rules.append("")
                rules.append("\(selector) { background-color: \(palette.backgroundColor.cssHex); color: \(palette.foregroundColor.cssHex); }")

                // Keep selector specificity low so sites can override a token by context.
                for kind in SyntaxTokenKind.allCases {
                    let style = palette.style(for: kind)
                    rules.append(":where(\(selector) > code) > .token.\(kind.rawValue) { \(css(for: style)) }")
                }
            }
        }
        return rules.joined(separator: "\n")
    }

    // A trailing space terminates each CSS escape even when a hex digit follows.
    private func cssString(_ value: String) -> String {
        // Match the HTML parser's normalization of raw attribute line endings.
        let normalized = value.replacing("\r\n", with: "\n").replacing("\r", with: "\n")
        var result = ""
        for scalar in normalized.unicodeScalars {
            switch scalar {
            case "a"..."z", "A"..."Z", "0"..."9", "-", "_":
                result.unicodeScalars.append(scalar)
            default:
                result += "\\\(String(scalar.value, radix: 16)) "
            }
        }
        return result
    }

    private func css(for style: SyntaxTextStyle) -> String {
        var declarations = ["color: \(style.foregroundColor.cssHex);"]

        if style.isBold {
            declarations.append("font-weight: 700;")
        }

        if style.isItalic {
            declarations.append("font-style: italic;")
        }

        if style.isUnderlined {
            declarations.append("text-decoration: underline;")
        }

        return declarations.joined(separator: " ")
    }

    private func escape<S: StringProtocol>(_ value: S) -> String {
        var result = ""
        result.reserveCapacity(value.utf8.count)

        // HTML delimiters are individual scalars even when a combining mark
        // joins one to the next character in the source.
        for scalar in value.unicodeScalars {
            switch scalar {
            case "&":
                result += "&amp;"
            case "<":
                result += "&lt;"
            case ">":
                result += "&gt;"
            case "\"":
                result += "&quot;"
            case "'":
                result += "&#39;"
            default:
                result.unicodeScalars.append(scalar)
            }
        }

        return result
    }
}
