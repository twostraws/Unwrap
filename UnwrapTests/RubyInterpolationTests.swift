//
//  RubyInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Ruby string interpolation")
struct RubyInterpolationTests {
    @Test("Only expression tokens and their delimiters gain interpolation scopes")
    func scopes() throws {
        let sample = HighlightingCase(##"puts "Hi #{greet(2)}#{@name}!" # done"##, [:])
        let code = try sample.highlighted(.ruby)
        let embedded = code.tokens.filter { $0.scopes.contains("interpolation") }

        #expect(code.tokens.map { String(code.source[$0.range]) } == [
            "puts", "\"Hi ", "#{", "greet", "2", "}", "#{", "@name", "}", "!\"", "# done"
        ])
        #expect(embedded.map(\.kind) == [.operator, .function, .number, .operator, .operator, .variable, .operator])
        for token in embedded {
            #expect(token.scopes == ["source.ruby", "interpolation", token.kind.rawValue])
        }
    }

    @Test("Nesting adds one scope per interpolation and resumes at the right depth")
    func nestedScopes() throws {
        let sample = HighlightingCase(##""outer #{"inner #@id #{compute(1)}"} done""##, [:])
        let code = try sample.highlighted(.ruby)
        let nested = code.tokens.filter { $0.scopes.dropFirst().starts(with: ["interpolation", "interpolation"]) }
        #expect(nested.map { String(code.source[$0.range]) } == ["#", "@id", "#{", "compute", "1", "}"])
        #expect(nested.map(\.kind) == [.operator, .variable, .operator, .function, .number, .operator])
        #expect(code.tokens.last?.scopes == ["source.ruby", "string"])
    }

    @Test("A brace in a heredoc belongs to its body, including inside an expression")
    func nestedHeredoc() throws {
        let sample = HighlightingCase(
            "\"start #{<<~DOC\n  } #{foo}\nDOC\n + value} finish #{again}\"",
            ["<<~DOC\n  } ": .string, "\nDOC": .string, "foo": .identifier, "+": .operator, "value": .identifier, " finish ": .string, "again": .identifier]
        )
        try sample.check(.ruby)
        let code = try sample.highlighted(.ruby)
        let nested = code.tokens.filter { $0.scopes.dropFirst().starts(with: ["interpolation", "interpolation"]) }
        #expect(nested.map { String(code.source[$0.range]) } == ["#{", "foo", "}"])
    }

    @Test("A deferred heredoc body keeps the scope of its marker")
    func deferredHeredoc() throws {
        let sample = HighlightingCase(
            "\"before #{<<~DOC} after\"\n  text #{first} #@name\nDOC\nputs 719",
            ["<<~DOC": .string, " after\"": .string, "text ": .string, "first": .identifier, "@name": .variable, "\nDOC": .string, "puts": .builtin, "719": .number]
        )
        try sample.check(.ruby)
        let code = try sample.highlighted(.ruby)
        let body = try #require(code.tokens.first { code.source[$0.range] == "text " })
        #expect(body.scopes == ["source.ruby", "interpolation", "string"])
        let nested = code.tokens.filter { $0.scopes.dropFirst().starts(with: ["interpolation", "interpolation"]) }
        #expect(nested.map { String(code.source[$0.range]) } == ["#{", "first", "}", "#", "@name"])
    }

    @Test(
        "String expressions accept nested Ruby literals, blocks, comments and partial edits",
        arguments: [
            HighlightingCase(##""outer #{label("inner #{n * 3}")}!" + tail"##, ["\"outer ": .string, "label": .function, "\"inner ": .string, "n": .identifier, "*": .operator, "3": .number, "!\"": .string, "tail": .identifier]),
            HighlightingCase(##""#{users.map { |u| { name: u.name } }.first[:name]} ok""##, ["map": .function, "name": .property, "first": .function, ":name": .string, " ok\"": .string]),
            HighlightingCase(##""a #{fetch("}", '}', 7)} b""##, ["fetch": .function, "\"}\"": .string, "'}'": .string, "7": .number, " b\"": .string]),
            HighlightingCase("\"café #{1 + # } ignored\r\n 2} end\".upcase", ["\"café ": .string, "# } ignored": .comment, "2": .number, " end\"": .string, "upcase": .function]),
            HighlightingCase("\"start #{\n=begin\n }\n=end\nvalue} finish #{again}\"", ["=begin\n }\n=end": .comment, "value": .identifier, " finish ": .string, "again": .identifier]),
            HighlightingCase("\"#{render(<<-'DOC')\r\n } #{raw}\r\n  DOC\r\n + count} ok\"", ["render": .function, "<<-'DOC'": .string, "} #{raw}\r\n  DOC": .string, "count": .identifier, " ok\"": .string]),
            HighlightingCase(##""#{ %q!}! + "}"} next""##, ["%q!}!": .string, "+": .operator, "\"}\"": .string, " next\"": .string]),
            HighlightingCase(##""#{ /}/.match?(text) } done""##, ["/}/": .regex, "match?": .function, "text": .identifier, " done\"": .string]),
            HighlightingCase(##""#{ ?} } ok""##, ["?}": .string, " ok\"": .string]),
            HighlightingCase(##""#{ ?\} } ok""##, [#"?\}"#: .string, " ok\"": .string]),
            HighlightingCase(##""total #{sum / 2 % 3} units""##, ["sum": .identifier, "/": .operator, "%": .operator, "3": .number, " units\"": .string]),
            HighlightingCase(##""#{sum /2} half" + tail"##, ["sum": .identifier, "/": .operator, "2": .number, " half\"": .string, "tail": .identifier]),
            HighlightingCase(##""result: #{compute(12, @input"##, ["\"result: ": .string, "#{": .operator, "compute": .function, "12": .number, "@input": .variable]),
            HighlightingCase("\"empty #{} done\"", ["\"empty ": .string, "#{": .operator, "}": .operator, " done\"": .string])
        ]
    )
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Shorthand interpolation consumes just the variable and honors escaped markers",
        arguments: [
            HighlightingCase("\"#@café/#@@count/#$name.end\"", ["#": .operator, "@café": .variable, "@@count": .variable, "$name": .variable, ".end\"": .string]),
            HighlightingCase("\"#$1suffix #$? #$! #$-w.\"", ["$1": .variable, "suffix ": .string, "$?": .variable, "$!": .variable, "$-w": .variable, ".\"": .string]),
            HighlightingCase(##""\#{raw} \#@name \#$value \\#{live} end""##, [##""\#{raw} \#@name \#$value \\"##: .string, "live": .identifier, " end\"": .string]),
            HighlightingCase("\"#@ #@@ #$ #plain text\"", ["\"#@ #@@ #$ #plain text\"": .string]),
            HighlightingCase("'#{ignored} #@name #$money'", ["'#{ignored} #@name #$money'": .string])
        ]
    )
    func variables(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Percent literals, symbols, commands and regexes retain their enclosing style",
        arguments: [
            HighlightingCase("%Q{outer {#{1 + 2}} end}", ["%Q{outer {": .string, "1": .number, "+": .operator, "2": .number, "} end}": .string]),
            HighlightingCase("s = %Q #{name} \ntrue", ["%Q ": .string, "name": .identifier, " ": .string, "true": .boolean]),
            HighlightingCase("%(hello #{name}) + %x(echo #@path)", ["%(hello ": .string, "name": .identifier, ")": .string, "%x(echo ": .string, "@path": .variable]),
            HighlightingCase(":\"item_#{id}\"", [":\"item_": .string, "id": .identifier, "\"": .string]),
            HighlightingCase("`echo #{value.to_s}`", ["`echo ": .string, "value": .identifier, "to_s": .function, "`": .string]),
            HighlightingCase(#"pattern = /^#{Regexp.escape(term)}\d+$/im"#, ["/^": .regex, "Regexp": .builtin, "escape": .function, "term": .identifier, #"\d+$/im"#: .regex]),
            HighlightingCase("path =~ %r{users/#@id/#{group(4)}$}ix", ["%r{users/": .regex, "@id": .variable, "/": .regex, "group": .function, "4": .number, "$}ix": .regex]),
            HighlightingCase(##"pattern = /\#{raw}\#@name/"##, [##"/\#{raw}\#@name/"##: .regex]),
            HighlightingCase("[%s|#{name}|, %i[#{name}], %w[#{name}], %q{#{name}}]", ["%s|#{name}|": .string, "%i[#{name}]": .string, "%w[#{name}]": .string, "%q{#{name}}": .string])
        ]
    )
    func literals(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Heredoc expressions stay in source order, including continued headers and quoted markers",
        arguments: [
            HighlightingCase("msg = <<~DOC\r\n  Hello #{user.name}!\r\n  DOC\r\ntrue", ["<<~DOC\r\n  Hello ": .string, "user": .identifier, "name": .function, "!\r\n  DOC": .string, "true": .boolean]),
            HighlightingCase("sql = <<-\"SQL\".strip\n  ids #{ids.join(\",\")}.\nSQL\nfalse", ["<<-\"SQL\"": .string, "strip": .function, "ids ": .string, "join": .function, "\",\"": .string, ".\nSQL": .string, "false": .boolean]),
            HighlightingCase("puts <<`CMD`\necho #@path\nCMD", ["<<`CMD`\necho ": .string, "@path": .variable, "\nCMD": .string]),
            HighlightingCase("send(<<A, \"#{tag}\", <<'B')\n#{first}\nA\n#{second}\nB\ndone!", ["tag": .identifier, "first": .identifier, "\nA": .string, "#{second}\nB": .string, "done!": .function]),
            HighlightingCase("values = []\nvalues <<ITEM\nputs \"#{user}\"\nresume_code = 719", ["<<": .operator, "ITEM": .className, "puts": .builtin, "user": .identifier, "resume_code": .identifier, "719": .number]),
            HighlightingCase("s = <<END\n\\#{literal} #$global #{call(4", ["<<END\n\\#{literal} ": .string, "$global": .variable, "call": .function, "4": .number])
        ]
    )
    func heredocs(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }
}
