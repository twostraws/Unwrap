//
//  PowerShellInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("PowerShell interpolation")
struct PowerShellInterpolationTests {
    @Test("Nested strings and subexpressions carry only their enclosing interpolation scopes")
    func nestedScopes() throws {
        let sample = HighlightingCase(#""outer $(Write-Output "inner $(1 + $n) $HOME") done"; return"#, [:])
        let result = try sample.highlighted(.powershell)
        #expect(result.tokens.map { String(sample.source[$0.range]) } == [
            "\"outer ", "$(", "Write-Output", "\"inner ", "$(", "1", "+", "$n", ")", " ", "$HOME", "\"", ")", " done\"", "return"
        ])
        #expect(result.tokens.map(\.kind) == [
            .string, .operator, .function, .string, .operator, .number, .operator, .variable,
            .operator, .string, .builtin, .string, .operator, .string, .keyword
        ])
        let depths = [0, 1, 1, 1, 2, 2, 2, 2, 2, 1, 2, 1, 1, 0, 0]
        for (token, depth) in zip(result.tokens, depths) {
            #expect(token.scopes == ["source.powershell"] + Array(repeating: "interpolation", count: depth) + [token.kind.rawValue])
        }
    }

    @Test("A subexpression decodes one level of escaped quotes and retains its source ranges", arguments: ["\"\"", "`\""])
    func escapedQuotes(_ delimiter: String) throws {
        let sample = HighlightingCase("\"x $(\(delimiter)inner $x $(2+3)\(delimiter)) end $last\"; return", [:])
        let result = try sample.highlighted(.powershell)
        #expect(result.tokens.map { String(sample.source[$0.range]) } == [
            "\"x ", "$(", "\(delimiter)inner ", "$x", " ", "$(", "2", "+", "3", ")", delimiter, ")", " end ", "$last", "\"", "return"
        ])
        #expect(result.tokens.map(\.kind) == [
            .string, .operator, .string, .variable, .string, .operator, .number, .operator,
            .number, .operator, .string, .operator, .string, .variable, .string, .keyword
        ])
        #expect(result.tokens.map { $0.scopes.count - 2 } == [0, 1, 1, 2, 1, 2, 2, 2, 2, 2, 1, 1, 0, 1, 0, 0])
    }

    @Test("Expandable strings interpolate simple references and subexpressions", arguments: [
        HighlightingCase(#""$?after $^then $$last $ok?yes""#, [
            "$?": .builtin, "after ": .string, "$^": .builtin, "then ": .string, "$$": .builtin, "last ": .string, "$ok?yes": .variable
        ]),
        HighlightingCase(#""$env:foo:bar::member $a² $b٣Ⅳ $½""#, [
            "$env:foo:bar": .variable, "::member ": .string, "$a": .variable, "² ": .string, "$b٣": .variable, "Ⅳ $½\"": .string
        ]),
        HighlightingCase(#""$² $Ⅻ $½""#, [#""$² $Ⅻ $½""#: .string]),
        HighlightingCase(#""x $(Get-Date -Format ""yyyy-MM-dd"") end""#, [
            "Get-Date": .function, "-Format": .attribute, "\"\"yyyy-MM-dd\"\"": .string, " end\"": .string
        ]),
        HighlightingCase(#""x $(""nested $(""""deep $var"""")!"") end""#, [
            "\"\"nested ": .string, "\"\"\"\"deep ": .string, "$var": .variable, "\"\"\"\"": .string,
            "!\"\"": .string, " end\"": .string
        ]),
        HighlightingCase(#""$(Write-Output ""hi # $name"") end"; return"#, [
            "Write-Output": .function, "\"\"hi # ": .string, "$name": .variable, "\"\"": .string, " end\"": .string, "return": .keyword
        ]),
        HighlightingCase(#""hi $script:総計${env:ProgramFiles(x86)}$user.Name[0] / $($user.Name[1])!""#, [
            "\"hi ": .string, "$script:総計": .variable, "${env:ProgramFiles(x86)}": .variable, "$user": .variable,
            ".Name[0] / ": .string, "$(": .operator, "Name": .property, "1": .number, ")": .operator, "!\"": .string
        ]),
        HighlightingCase("“$? $$ $^ ${HoMe}: $env:Path $ok? $first-$last”", [
            "$?": .builtin, "$$": .builtin, "$^": .builtin, "${HoMe}": .builtin, "$env:Path": .variable,
            "$ok?": .variable, "$first": .variable, "-": .string, "$last": .variable, "”": .string
        ]),
        HighlightingCase(#""${a`}b}$(${with)bracket} + 2)$(Get-Item -Path 'a)b') end""#, [
            "${a`}b}": .variable, "${with)bracket}": .variable, "2": .number, "Get-Item": .function,
            "-Path": .attribute, "'a)b'": .string, " end\"": .string
        ]),
        HighlightingCase(#""$([Math]::Max((1 + 2), 3)) / $(Write-Output hello#world)""#, [
            "Math": .className, "Max": .function, "1": .number, "2": .number, "3": .number,
            " / ": .string, "Write-Output": .function, "hello#world": .identifier, ")": .operator, "\"": .string
        ]),
        HighlightingCase("\"$(1 + # ) \"\r\n2 <# ) '( #>) done\"; Get-Date", [
            "1": .number, "# ) \"": .comment, "2": .number, "<# ) '( #>": .comment, " done\"": .string, "Get-Date": .function
        ]),
        HighlightingCase(#""`$skip `$(3) ""quoted"" ``$live $ @splat""#, [
            #""`$skip `$(3) ""quoted"" ``"#: .string, "$live": .variable, " $ @splat\"": .string
        ]),
        HighlightingCase("'$plain $(Get-Item)' + ‘$name’", ["'$plain $(Get-Item)'": .string, "‘$name’": .string]),
        HighlightingCase("\"partial $(Get-Item -Path $dir", [
            "\"partial ": .string, "$(": .operator, "Get-Item": .function, "-Path": .attribute, "$dir": .variable
        ])
    ])
    func expandableStrings(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }

    @Test("Only expandable here-strings interpolate and each here-string owns its footer", arguments: [
        HighlightingCase("@\"\n$(Write-Output \"\" $arg) $after\n\"@; return", [
            "Write-Output": .function, "\"\"": .string, "$arg": .variable, ")": .operator, "$after": .variable, "return": .keyword
        ]),
        HighlightingCase("@\" \r\n`$no \"$name\"\r\n  \"@ $(Get-Date -Format 't')\r\n\"@ | Out-String", [
            "@\" \r\n`$no \"": .string, "$name": .variable, "\"\r\n  \"@ ": .string, "Get-Date": .function,
            "-Format": .attribute, "'t'": .string, "\r\n\"@": .string, "Out-String": .function
        ]),
        HighlightingCase("@'\n$no $(2)\n'@; return", ["@'\n$no $(2)\n'@": .string, "return": .keyword]),
        HighlightingCase("@\"\n$(Write-Output @\"\n) $n\n\"@) $after\n\"@; return", [
            "Write-Output": .function, "@\"\n) ": .string, "$n": .variable, ")": .operator,
            "$after": .variable, "\n\"@": .string, "return": .keyword
        ]),
        HighlightingCase("@\"\npartial $name $(4 + 5", [
            "@\"\npartial ": .string, "$name": .variable, "$(": .operator, "4": .number, "+": .operator, "5": .number
        ])
    ])
    func hereStrings(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }

    @Test("An unfinished expansion can end at the outer delimiter before a new statement", arguments: [
        HighlightingCase("\"before $(42\"\n$post = 81", ["42": .number, "\"": .string]),
        HighlightingCase("\"before ${x\"\r\n$post = 81", ["${x": .variable, "\"": .string]),
        HighlightingCase("@\"\nbefore $(42\n\"@\n$post = 81", ["42": .number, "\"@": .string]),
        HighlightingCase("\"first $(42\"\n\"second $live\"\n$post = 81", [
            "42": .number, "\"second ": .string, "$live": .variable
        ])
    ])
    func unfinishedExpansions(_ sample: HighlightingCase) throws {
        let result = try sample.highlighted(.powershell)
        for (text, kind) in sample.expectations {
            #expect(result.tokens.contains { $0.kind == kind && sample.source[$0.range] == text })
        }
        let statement = result.tokens.suffix(3)
        #expect(statement.map { String(sample.source[$0.range]) } == ["$post", "=", "81"])
        #expect(statement.map(\.kind) == [.variable, .operator, .number])
        #expect(statement.allSatisfy { !$0.scopes.contains("interpolation") })
    }

    @Test("Matching closers take precedence over a quote or apparent footer in a multiline expansion", arguments: [
        HighlightingCase("\"before $(Write-Output \"\n$nested\n\") after\"; return", [
            "Write-Output": .function, "\"\n": .string, "$nested": .variable, "\n\"": .string, ")": .operator,
            " after\"": .string, "return": .keyword
        ]),
        HighlightingCase("\"before ${x\"\r\ny} after\"; return", [
            "${x\"\r\ny}": .variable, " after\"": .string, "return": .keyword
        ]),
        HighlightingCase("@\"\nbefore $(\n\"@\ninner\") after\n\"@; return", [
            "\"@\ninner\"": .string, ")": .operator, " after\n\"@": .string, "return": .keyword
        ])
    ])
    func multilineExpansions(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }
}
