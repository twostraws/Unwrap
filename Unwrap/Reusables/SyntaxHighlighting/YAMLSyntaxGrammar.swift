//
//  YAMLSyntaxGrammar.swift
//  Unwrap
//

nonisolated struct YAMLSyntaxGrammar: SyntaxGrammar {
    func tokens(in source: String) -> [SyntaxToken] {
        // Compile at most once per document without sharing Regex across tasks.
        lazy var blockMarker = #/[|>](?:[1-9][+-]?|[+-][1-9]?)?(?=\s|$)/#
        lazy var number = #/
            [+-]?
            (?:
                0x[0-9a-fA-F]+
              | 0o[0-7]+
              | 0b[01]+
              | (?:[0-9]+(?:_[0-9]+)*(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?
            )
            /#

        var tokens = [SyntaxToken]()
        var input = source.first == "\u{feff}" ? source.dropFirst() : source[...]
        var flowDepth = 0

        // A scalar can start on a later line, even after intervening comments.
        var parentIndent = 0
        var stringTag = false

        func consume(_ kind: SyntaxTokenKind, _ text: Substring) {
            let range = text.startIndex..<text.endIndex
            tokens.append(SyntaxToken(kind: kind, range: range, scopes: ["source.yaml", kind.rawValue]))
            input = input[text.endIndex...]
        }

        while input.isEmpty == false {
            var keyIndent = input.prefix(while: isSpace).count
            var explicitKey = false
            var blockHeader: Substring?
            var tagDirective = false

            if input.first == "%" {
                let directive = input.prefix { !$0.isWhitespace }
                tagDirective = directive == "%TAG"
                consume(.directive, directive)
            } else if isDocumentMarker(input) {
                flowDepth = 0
                parentIndent = 0
                stringTag = false
                consume(.operator, input.prefix(3))
            }

            while let first = input.first, first.isNewline == false {
                let inFlow = flowDepth > 0
                if isSpace(first) {
                    input = input.drop(while: isSpace)
                } else if first == "#" {
                    consume(.comment, input.prefix { !$0.isNewline })
                } else if tagDirective {
                    consume(.tag, input.prefix { !isSpace($0) && !$0.isNewline })
                } else if isFlowDelimiter(first) {
                    if first == "[" || first == "{" {
                        flowDepth += 1
                    } else if first == "]" || first == "}" {
                        flowDepth = max(0, flowDepth - 1)
                    }
                    explicitKey = false
                    stringTag = false
                    consume(.operator, input.prefix(1))
                } else if first == "&" || first == "*" || first == "!" {
                    let name = property(in: input)
                    if first == "!" {
                        stringTag = name == "!!str" || name == "!<tag:yaml.org,2002:str>" || name == "!"
                    }
                    consume(first == "!" ? .tag : .variable, name)
                } else if first == "-" || first == "?" || first == ":",
                          isSeparated(input, inFlow: inFlow) {
                    explicitKey = first == "?"
                    stringTag = false
                    parentIndent = keyIndent
                    consume(.operator, input.prefix(1))
                    // In "- run: |" the mapping starts at "run". In "- |" the dash owns the block.
                    if first == "-" {
                        keyIndent += 1 + input.prefix(while: isSpace).count
                    }
                } else if !inFlow, first == "|" || first == ">",
                          let header = input.prefixMatch(of: blockMarker) {
                    blockHeader = header.output
                    stringTag = false
                    consume(.operator, header.output)
                } else {
                    let quoted = first == "'" || first == "\""
                    let text = quoted
                        ? quotedScalar(in: input, quote: first, parentIndent: parentIndent, inFlow: inFlow)
                        : plainScalar(in: input, parentIndent: parentIndent, inFlow: inFlow)
                    let suffix = input[text.endIndex...].drop(while: isSpace)
                    let hasColon = suffix.first == ":" && (quoted || isSeparated(suffix, inFlow: inFlow))
                    if explicitKey || hasColon {
                        consume(.attribute, text)
                    } else {
                        consume(quoted || stringTag ? .string : scalarKind(text, number: number), text)
                    }
                    explicitKey = false
                    stringTag = false
                    if hasColon {
                        parentIndent = keyIndent
                        consume(.operator, suffix.prefix(1))
                    }
                }
            }

            input = input.dropFirst()
            if let blockHeader {
                let offset = blockHeader.compactMap(\.wholeNumberValue).first
                let body = blockBody(in: input, parentIndent: parentIndent, offset: offset)
                if !body.isEmpty {
                    consume(.string, body)
                }
            }
        }

        return tokens
    }

    private func isSpace(_ character: Character) -> Bool {
        character == " " || character == "\t"
    }

    private func isFlowDelimiter(_ character: Character) -> Bool {
        "[]{},".contains(character)
    }

    private func isDocumentMarker(_ input: Substring) -> Bool {
        (input.hasPrefix("---") || input.hasPrefix("...")) && input.dropFirst(3).first?.isWhitespace != false
    }

    private func isSeparated(_ input: Substring, inFlow: Bool) -> Bool {
        guard let next = input.dropFirst().first else { return true }
        return next.isWhitespace || (inFlow && isFlowDelimiter(next))
    }

    private func property(in input: Substring) -> Substring {
        if input.hasPrefix("!<") {
            let verbatim = input.prefix { !$0.isWhitespace && $0 != ">" }
            if input[verbatim.endIndex...].first == ">" {
                return input[...verbatim.endIndex]
            }
            return verbatim
        }

        return input.prefix { !$0.isWhitespace && !isFlowDelimiter($0) }
    }

    // Quotes, punctuation and even spaces can be part of a plain scalar. Only a
    // separated "#" starts a comment and only a separated ":" ends a plain key.
    private func plainScalar(in input: Substring, parentIndent: Int, inFlow: Bool) -> Substring {
        var rest = input.dropFirst()
        var end = rest.startIndex
        while let first = rest.first {
            if first.isNewline {
                guard let next = continuation(after: rest, parentIndent: parentIndent, inFlow: inFlow) else { break }
                rest = next
                continue
            }

            if first == "#" && rest.startIndex != end { break }
            if first == ":" && isSeparated(rest, inFlow: inFlow) { break }
            if inFlow && isFlowDelimiter(first) { break }
            rest = rest.dropFirst()
            if !isSpace(first) {
                end = rest.startIndex
            }
        }
        return input[..<end]
    }

    private func quotedScalar(in input: Substring, quote: Character, parentIndent: Int, inFlow: Bool) -> Substring {
        var rest = input.dropFirst()
        while let first = rest.first {
            if first.isNewline {
                guard let next = continuation(after: rest, parentIndent: parentIndent, inFlow: inFlow) else { break }
                rest = next
                continue
            }

            rest = rest.dropFirst()
            if first == quote {
                guard quote == "'", rest.first == "'" else { break }
                rest = rest.dropFirst()
            } else if quote == "\"", first == "\\", rest.first?.isNewline == false {
                rest = rest.dropFirst()
            }
        }
        return input[..<rest.startIndex]
    }

    private func continuation(after newline: Substring, parentIndent: Int, inFlow: Bool) -> Substring? {
        var rest = newline
        while rest.first?.isNewline == true {
            let indent = rest.dropFirst().prefix(while: isSpace)
            rest = rest[indent.endIndex...]
            if indent.isEmpty, isDocumentMarker(rest) { return nil }
            if rest.first?.isNewline != true, !inFlow, indent.count <= parentIndent { return nil }
        }
        return rest.isEmpty ? nil : rest
    }

    // The first nonblank line establishes the content indentation unless the
    // header specifies it. A less indented line belongs to the surrounding YAML.
    private func blockBody(in input: Substring, parentIndent: Int, offset: Int?) -> Substring {
        var requiredIndent = offset.map { parentIndent + $0 }
        var rest = input
        var end = input.startIndex

        while !rest.isEmpty {
            let line = rest.prefix { !$0.isNewline }
            let spaces = line.prefix { $0 == " " }
            if spaces.endIndex != line.endIndex {
                let indent = spaces.count
                guard indent >= (requiredIndent ?? (parentIndent + 1)) else { break }
                requiredIndent = requiredIndent ?? indent
                end = line.endIndex
            }
            rest = rest[line.endIndex...].dropFirst()
        }
        return input[..<end]
    }

    private func scalarKind(_ value: Substring, number: Regex<Substring>) -> SyntaxTokenKind {
        switch value.lowercased() {
        case "null", "~": return .keyword
        case "true", "false", "yes", "no", "on", "off": return .boolean
        case ".nan", ".inf", "+.inf", "-.inf": return .number
        default: break
        }

        guard let first = value.first, first.isNumber || "+-.".contains(first) else { return .string }
        return value.wholeMatch(of: number) == nil ? .string : .number
    }
}
