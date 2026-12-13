//
//  JavaScriptLexing+Literals.swift
//  Unwrap
//

nonisolated extension JavaScriptLexing {
    static func regexEnd(in source: String, from start: String.Index) -> String.Index {
        var index = source.index(after: start)
        var inClass = false
        while index < source.endIndex, !source[index].isECMAScriptLineTerminator {
            let character = source[index]
            source.formIndex(after: &index)
            if character == "\\" {
                if index < source.endIndex, !source[index].isECMAScriptLineTerminator {
                    source.formIndex(after: &index)
                }
            } else if character == "[" {
                inClass = true
            } else if character == "]" {
                inClass = false
            } else if character == "/", !inClass {
                while index < source.endIndex, source[index].isLetter {
                    source.formIndex(after: &index)
                }
                break
            }
        }
        return index
    }

    /// Scan only the literal part. The normal scanner handles the code after
    /// ${, including regexes, nested templates, TypeScript and JSX. A closing
    /// brace at the saved depth resumes this template instead of ending a block.
    mutating func templateSegment(_ context: Context) -> SyntaxToken {
        let source = context.source
        var index = source.index(after: context.index)
        if source[context.index] == "}" {
            substitutionBraces.removeLast()
            templateDelimiters.append((context.token(.operator, to: index), substitutionBraces.count))
        }

        while index < source.endIndex {
            let start = index
            let character = source[index]
            source.formIndex(after: &index)
            if character == "\\" {
                if index < source.endIndex { source.formIndex(after: &index) }
            } else if character == "`" {
                break
            } else if character == "$", source[index...].first == "{" {
                source.formIndex(after: &index)
                substitutionBraces.append(context.braceDepth)
                templateDelimiters.append((context.scanner.token(.operator, start..<index), substitutionBraces.count))
                break
            }
        }
        return context.token(.string, to: index)
    }

    /// Each scan step produces one token. Split the delimiters off the literal
    /// segments and scope the already classified expressions in source order.
    func highlightingTemplates(in tokens: [SyntaxToken]) -> [SyntaxToken] {
        guard !templateDelimiters.isEmpty else { return tokens }
        var delimiters = templateDelimiters[...]
        var result = [SyntaxToken]()
        result.reserveCapacity(tokens.count + delimiters.count)
        var depth = 0

        for token in tokens {
            var start = token.range.lowerBound
            while let delimiter = delimiters.first, delimiter.token.range.lowerBound < token.range.upperBound {
                if start < delimiter.token.range.lowerBound {
                    let segment = SyntaxToken(kind: .string, range: start..<delimiter.token.range.lowerBound, scopes: token.scopes)
                    result.append(segment.inInterpolation(depth: depth))
                }
                result.append(delimiter.token.inInterpolation(depth: max(depth, delimiter.depthAfter)))
                depth = delimiter.depthAfter
                start = delimiter.token.range.upperBound
                delimiters.removeFirst()
            }
            if start < token.range.upperBound {
                let remainder = SyntaxToken(kind: token.kind, range: start..<token.range.upperBound, scopes: token.scopes)
                result.append(remainder.inInterpolation(depth: depth))
            }
        }
        return result
    }
}
