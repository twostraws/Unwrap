//
//  PHPInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@MainActor
@Suite("PHP string interpolation")
struct PHPInterpolationTests {
    @Test("Basic interpolation includes one property or one unquoted offset", arguments: [
        HighlightingCase(#"echo B"Hi $café$日本語, $_SERVER[HTTP_HOST]!"; return 0;"#,
                         [#"B"Hi "#: .string, "$café": .variable, "$日本語": .variable, "$_SERVER": .builtin,
                          "HTTP_HOST": .identifier, #"!""#: .string, "return": .keyword]),
        HighlightingCase(#""$user->match->other $this?->name() tail""#,
                         ["$user": .variable, "->": .operator, "match": .property, "->other ": .string,
                          "$this": .builtin, "?->": .operator, "name": .property, #"() tail""#: .string]),
        HighlightingCase(#""$word[-2][3] $map[$index] $flags[true] end""#,
                         ["$word": .variable, "[": .operator, "-": .operator, "2": .number, "]": .operator, "[3] ": .string, "$map": .variable,
                          "$index": .variable, "$flags": .variable, "true": .identifier, #" end""#: .string]),
        HighlightingCase(#"echo "Price $2, \$hidden, { \$also }, \\$visible.";"#,
                         [#""Price $2, \$hidden, { \$also }, \\"#: .string, "$visible": .variable, #".""#: .string]),
        HighlightingCase(#"echo 'no {$code}', b'$other', `echo \$escaped $name {$data[3]}!`;"#,
                         ["'no {$code}'": .string, "b'$other'": .string, #"`echo \$escaped "#: .string,
                          "$name": .variable, "$data": .variable, "3": .number, "!`": .string])
    ])
    func basic(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("PHP accepts every non-ASCII byte in variable names and heredoc labels", arguments: [
        HighlightingCase(#""$©2025 $a·b $12abc""#, ["$©2025": .variable, "$a·b": .variable, #" $12abc""#: .string]),
        HighlightingCase(#""$a—see $ß… $x。""#, ["$a—see": .variable, "$ß…": .variable, "$x。": .variable]),
        HighlightingCase(#""$３rd $²fold $·more""#, ["$３rd": .variable, "$²fold": .variable, "$·more": .variable]),
        HighlightingCase(#""{$na·me->値。}""#, ["$na·me": .variable, "値。": .property]),
        HighlightingCase(#""$a[¶] $b->© $c?->x。""#, ["¶": .identifier, "©": .property, "x。": .property]),
        HighlightingCase("\"$cost\u{A0}USD\"", ["$cost\u{A0}USD": .variable]),
        HighlightingCase("echo <<<E\n$name\nE—literal $other\nE; return 7;",
                         ["$name": .variable, "\nE—literal ": .string, "$other": .variable, "\nE": .string, "return": .keyword]),
        HighlightingCase("echo <<<©\nHi $name\n©; return 7;",
                         ["<<<©\nHi ": .string, "$name": .variable, "\n©": .string, "return": .keyword]),
        HighlightingCase("echo <<<'E'\n$name\nE—literal $other\nE; return 7;",
                         ["<<<'E'\n$name\nE—literal $other\nE": .string, "return": .keyword]),
        HighlightingCase("echo <<<É\nE\u{301} $name\nÉ; return 7;",
                         ["<<<É\nE\u{301} ": .string, "$name": .variable, "\nÉ": .string, "return": .keyword])
    ])
    func phpIdentifiers(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("Curly interpolation parses PHP code and returns to the enclosing string", arguments: [
        HighlightingCase(#"echo "Hello {$user->format(2, "}")}{$data['key']}!"; $next = 9;"#,
                         [#""Hello "#: .string, "{": .operator, "$user": .variable, "format": .function, "2": .number,
                          #""}""#: .string, "$data": .variable, "'key'": .string, "}": .operator, #"!""#: .string, "$next": .variable]),
        HighlightingCase(#""X ${match} ${lookup(3)} {${choose(4)}} Y""#,
                         ["${": .operator, "match": .variable, "lookup": .function, "3": .number,
                          "choose": .function, "4": .number, #" Y""#: .string]),
        HighlightingCase(#""{\$hidden} ${user['}']}{$rows["key {$item->id}"]} done""#,
                         [#""{\$hidden} "#: .string, "user": .variable, "'}'": .string, "$rows": .variable,
                          #""key "#: .string, "$item": .variable, "id": .property, #" done""#: .string]),
        HighlightingCase("echo \"{$obj->{field(/* } */ 4, // } \n 5, # } \n 6)}} after\"; return true;",
                         ["$obj": .variable, "field": .function, "/* } */": .comment, "// } ": .comment, "# } ": .comment,
                          "6": .number, " after\"": .string, "return": .keyword]),
        HighlightingCase(#"echo "partial {$rows[index(15)]['x']"#,
                         [#""partial "#: .string, "{": .operator, "$rows": .variable, "index": .function, "15": .number, "'x'": .string])
    ])
    func curly(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("An unfinished substitution can end at the statement's closing quote", arguments: [
        HighlightingCase(#"echo "start {$name"; $resume = 679;"#,
                         [#""start "#: .string, "{": .operator, "$name": .variable, "\"": .string, "$resume": .variable, "679": .number]),
        HighlightingCase(#"echo "start ${"; $resume = 679;"#,
                         [#""start "#: .string, "${": .operator, "\"": .string, "$resume": .variable, "679": .number]),
        HighlightingCase("echo \"before {$thing\";\n$follow = \"another $name\"; $resume = 679;",
                         ["$thing": .variable, "$follow": .variable, "\"another ": .string, "$name": .variable, "$resume": .variable, "679": .number])
    ])
    func missingBrace(_ sample: HighlightingCase) throws {
        try sample.check(.php)
        let result = try sample.highlighted(.php)
        let resumed = try #require(result.tokens.first { sample.source[$0.range] == "$resume" })
        #expect(resumed.scopes == ["source.php", "variable"])
    }

    @Test("Semicolons can start valid nested and multiline strings", arguments: [
        HighlightingCase(#"echo "start ${";token"} done"; return 2;"#,
                         [#"";token""#: .string, "}": .operator, #" done""#: .string, "return": .keyword]),
        HighlightingCase("echo \"{$obj->format(\";\n$inner\", 3)} done\"; return 4;",
                         ["format": .function, "\";\n": .string, "$inner": .variable, "3": .number, " done\"": .string, "return": .keyword]),
        HighlightingCase(#"echo "A {$map[";"]} B {$other[";key"]} C"; return 5;"#,
                         [#"";""#: .string, " B ": .string, #"";key""#: .string, #" C""#: .string, "return": .keyword])
    ])
    func nestedSemicolons(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("Heredocs interpolate across lines and nowdocs stay literal", arguments: [
        HighlightingCase("echo b<<<\"TEXT\"\r\n  \\$literal $name\r\n  {$obj->label(1)}!\r\n  TEXT;\r\nreturn 2;",
                         ["b<<<\"TEXT\"\r\n  \\$literal ": .string, "$name": .variable, "$obj": .variable, "label": .function,
                          "1": .number, "!\r\n  TEXT": .string, "return": .keyword]),
        HighlightingCase("echo <<<'RAW'\n  {$ignored[0]} ${also} $name\n  RAW; echo \"$shown\";",
                         ["<<<'RAW'\n  {$ignored[0]} ${also} $name\n  RAW": .string, "$shown": .variable]),
        HighlightingCase("echo <<<DOC\n$path\\\nDOC;\nreturn 3;",
                         ["<<<DOC\n": .string, "$path": .variable, "\\\nDOC": .string, "return": .keyword]),
        HighlightingCase("echo <<<OUT\n{$obj->format(<<<'KEY'\nOUT\n} $hidden\nKEY)}: $tail\nOUT;\nreturn true;",
                         ["$obj": .variable, "format": .function, "<<<'KEY'\nOUT\n} $hidden\nKEY": .string,
                          ": ": .string, "$tail": .variable, "\nOUT": .string, "return": .keyword])
    ])
    func heredocs(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("Scopes track nested substitutions and reset at each closing delimiter")
    func nestedScopes() throws {
        let source = #"echo "A {$data["key $id"]} Z"; $outside;"#
        let result = try HighlightingCase(source, [:]).highlighted(.php)
        #expect(result.tokens.map { String(source[$0.range]) } == [
            "echo", #""A "#, "{", "$data", #""key "#, "$id", "\"", "}", #" Z""#, "$outside"
        ])
        #expect(result.tokens.map { $0.scopes.filter { $0 == "interpolation" }.count } == [0, 0, 1, 1, 1, 2, 1, 1, 0, 0])
        let id = try #require(result.tokens.first { source[$0.range] == "$id" })
        #expect(id.scopes == ["source.php", "interpolation", "interpolation", "variable"])
    }
}
