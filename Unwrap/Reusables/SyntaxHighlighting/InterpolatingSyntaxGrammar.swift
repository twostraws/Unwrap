//
//  InterpolatingSyntaxGrammar.swift
//  Unwrap
//

nonisolated protocol InterpolatingSyntaxGrammar: SyntaxGrammar {
    /// Keep each literal intact for the outer scanner's lookbehind. Collect only
    /// its immediate substitutions. Each expression handles its own literals.
    func scan(_ source: String, interpolations: StringInterpolations) -> [SyntaxToken]
}

nonisolated extension InterpolatingSyntaxGrammar {
    func tokens(in source: String) -> [SyntaxToken] {
        tokens(in: source, depth: 0)
    }

    private func tokens(in source: String, depth: Int) -> [SyntaxToken] {
        let interpolations = StringInterpolations()
        let tokens = scan(source, interpolations: interpolations)
        guard depth < StringInterpolations.maximumDepth, !interpolations.spans.isEmpty else { return tokens }

        var pending = interpolations.spans[...]
        var result = [SyntaxToken]()
        result.reserveCapacity(tokens.count + pending.count)
        for token in tokens {
            guard let next = pending.first, next.range.lowerBound < token.range.upperBound else {
                result.append(token)
                continue
            }
            var cursor = token.range.lowerBound
            func appendLiteral(until end: String.Index) {
                guard cursor < end else { return }
                result.append(SyntaxToken(kind: token.kind, range: cursor..<end, scopes: token.scopes))
            }

            while let span = pending.first, span.range.lowerBound < token.range.upperBound {
                pending.removeFirst()
                // Incomplete source can end a literal early. Never expand beyond its bounds.
                guard span.range.lowerBound >= cursor, span.range.upperBound <= token.range.upperBound,
                      depth + span.depth <= StringInterpolations.maximumDepth else { continue }

                appendLiteral(until: span.range.lowerBound)
                if let kind = span.kind {
                    let marker = SyntaxToken(kind: kind, range: span.range, scopes: token.scopes.dropLast() + [kind.rawValue])
                    result.append(marker.inInterpolation(depth: span.depth))
                } else {
                    let body = source[span.range]
                    let expression = String(body)
                    let grammar = span.grammar ?? self
                    for inner in grammar.tokens(in: expression, depth: depth + span.depth) {
                        let range = inner.rebasedRange(from: expression, to: body)
                        let scoped = inner.inInterpolation(depth: span.depth)
                        result.append(SyntaxToken(kind: scoped.kind, range: range, scopes: scoped.scopes))
                    }
                }
                cursor = span.range.upperBound
            }
            appendLiteral(until: token.range.upperBound)
        }
        return result
    }
}
