//
//  BashInterpolationTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Bash interpolation")
struct BashInterpolationTests {
    @Test("Command substitutions return to the surrounding literal", arguments: [
        HighlightingCase(#"echo "today: `printf '%02d' 12`!"; pwd"#, [#""today: "#: .string, "`": .operator, "printf": .builtin, "'%02d'": .string, "12": .number, #"!""#: .string, "pwd": .builtin]),
        HighlightingCase(#"echo `echo \`printf 5\`` && pwd"#, [#"\`"#: .operator, "printf": .builtin, "5": .number, "pwd": .builtin]),
        HighlightingCase("echo \"$(say() { printf ')'; } # )\n say) tail\"", ["say": .function, "')'": .string, "# )": .comment, " tail\"": .string]),
        HighlightingCase(#"echo "${ printf '%s' 7; }${| REPLY=42; } tail""#, ["printf": .builtin, "7": .number, "${|": .operator, "REPLY": .variable, "42": .number, #" tail""#: .string]),
        HighlightingCase(#"echo "$(case "$x" in a|b) printf 7 ;; *) pwd ;; esac) tail""#, ["case": .keyword, "in": .keyword, "printf": .builtin, "7": .number, "pwd": .builtin, "esac": .keyword, #" tail""#: .string]),
        HighlightingCase(#"echo $"résultat $((n + (16#ff << 2)))$(pwd)`echo 4` end""#, [#"$"résultat "#: .string, "n": .variable, "16#ff": .number, "<<": .operator, "))": .operator, "pwd": .builtin, "4": .number, #" end""#: .string])
    ])
    func commands(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Line continuations join names and expansion introducers without losing source ranges", arguments: [
        HighlightingCase("echo \"$long\\\nName tail\"", ["$long\\\nName": .variable, " tail\"": .string]),
        HighlightingCase("echo \"$\\\n(printf 6) $\\\n{na\\\nme}!\"", ["$\\\n(": .operator, "printf": .builtin, "6": .number, "$\\\n{na\\\nme}": .variable, "!\"": .string]),
        HighlightingCase("cat <<END\n$fir\\\nst and ${oth\\\ner:-$next}\nEND\npwd", ["$fir\\\nst": .variable, "oth\\\ner": .variable, "$next": .variable, "pwd": .builtin]),
        HighlightingCase("echo \"$short\\\\\nName $end\"", ["$short": .variable, "\\\\\nName ": .string, "$end": .variable])
    ])
    func continuations(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Quotes in substitution operands follow the surrounding shell context", arguments: [
        HighlightingCase(#"echo "${val#'$pattern'} ${val/foo/'$(pwd)'} ${other:-'$live'}""#, ["'$pattern'": .string, "'$(pwd)'": .string, "$live": .variable]),
        HighlightingCase(#"echo "`printf '%s' "\$expanded" '\$literal'` tail""#, ["$expanded": .variable, #"'\$literal'"#: .string, #" tail""#: .string]),
        HighlightingCase(#"echo "$(case "$x" in [)]) printf 7 ;; esac) tail""#, ["printf": .builtin, "7": .number, "esac": .keyword, #" tail""#: .string]),
        HighlightingCase(#"echo "$[values[3] + 17] $((${other:-2} + 1)) tail""#, ["$[": .operator, "values": .variable, "3": .number, "+": .operator, "17": .number, "other": .variable, "2": .number, #" tail""#: .string])
    ])
    func nestedOperands(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Leaving the quoted word restores ordinary shell scopes")
    func unquotedName() throws {
        let source = #"echo "$(pwd)"$name"tail""#
        let code = try HighlightingCase(source, [:]).highlighted(.bash)
        #expect(code.tokens.first { source[$0.range] == "$name" }?.scopes == ["source.bash", "variable"])
    }

    @Test("Backticks remove one layer of escaping before the command is parsed")
    func backtickEscaping() throws {
        let source = #"echo "`echo $plain \$live \\$skip \\\$alsoSkip \\\\$again "\\$quotedSkip"` tail""#
        let code = try HighlightingCase(source, [:]).highlighted(.bash)
        let variables = code.tokens.filter { $0.kind == .variable }
        #expect(variables.map { String(source[$0.range]) } == ["$plain", "$live", "$again"])
        #expect(code.tokens.first { source[$0.range] == #"\\$skip"# }?.scopes == ["source.bash", "interpolation", "string"])
        #expect(code.tokens.last?.scopes == ["source.bash", "string"])
    }

    @Test("A backquoted heredoc delimiter stays literal and ends the document")
    func backquotedDelimiter() throws {
        let source = "cat <<`printf xyz`\n$inside\n`printf xyz`\nif true; then :; fi"
        let code = try HighlightingCase(source, [:]).highlighted(.bash)
        let delimiters = code.tokens.filter { source[$0.range] == "`printf xyz`" }
        #expect(delimiters.map(\.kind) == [.string, .string])
        #expect(code.tokens.first { source[$0.range] == "then" }?.scopes == ["source.bash", "keyword"])
    }

    @Test("Unbraced parameters stop before non-ASCII text")
    func variableBoundaries() throws {
        let sample = HighlightingCase(#"echo "$nameé $東京 $école $file_23東京!""#, [
            "$name": .variable, "é $東京 $école ": .string, "$file_23": .variable, #"東京!""#: .string
        ])
        try sample.check(.bash)
    }

    @Test("Each substitution adds a scope to its delimiters and contents")
    func scopes() throws {
        let source = #"echo "a$(printf "%s" "$((n+2))")$name${10}b"; pwd"#
        let code = try HighlightingCase(source, [:]).highlighted(.bash)
        #expect(code.tokens.map { String(source[$0.range]) } == [
            "echo", "\"a", "$(", "printf", "\"%s\"", "\"", "$((", "n", "+", "2", "))", "\"", ")", "$name", "${10}", "b\"", ";", "pwd"
        ])
        #expect(code.tokens.map { $0.scopes.filter { $0 == "interpolation" }.count } == [
            0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 2, 1, 1, 1, 1, 0, 0, 0
        ])
        #expect(code.tokens.first { source[$0.range] == "2" }?.scopes == ["source.bash", "interpolation", "interpolation", "number"])
    }

    @Test("Parameter operands contain shell expansions, not commands by default", arguments: [
        HighlightingCase(#"echo "before ${user:-${fallback:-$(printf '%s' "}")}} after""#, ["${": .operator, "user": .variable, ":-": .operator, "fallback": .variable, "printf": .builtin, #""}""#: .string, "}": .operator, #" after""#: .string]),
        HighlightingCase(#"echo "${files[i+2]:-$(printf 8)}${text:offset:4}""#, ["files": .variable, "i": .variable, "+": .operator, "2": .number, "printf": .builtin, "8": .number, "offset": .variable, "4": .number]),
        HighlightingCase(#"echo "${text//$pattern/`printf %s "$value"`}" && pwd"#, ["text": .variable, "//": .operator, "$pattern": .variable, "printf": .builtin, "$value": .variable, "pwd": .builtin]),
        HighlightingCase(#"echo "${path:-echo # plain \} $USER!}" "#, [#"echo # plain \} "#: .string, "$USER": .variable, "!": .string])
    ])
    func parameters(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Single quotes, ANSI-C strings, and backslashes can suppress substitutions")
    func literalText() throws {
        let source = #"echo '`pwd` $skip' $'$(echo 2)' "\$skip \`pwd\` \$(echo 3) \\$active \$\{x}""#
        let code = try HighlightingCase(source, [:]).highlighted(.bash)
        let interpolated = code.tokens.filter { $0.scopes.contains("interpolation") }
        #expect(interpolated.map { String(source[$0.range]) } == ["$active"])
    }

    @Test("Only an unquoted heredoc delimiter enables substitutions", arguments: [
        HighlightingCase("cat <<END\n'$name' \"$(printf ')')\" $((n + 4)) `pwd`!\nEND\ntrue", ["$name": .variable, "printf": .builtin, "')'": .string, "n": .variable, "4": .number, "pwd": .builtin, "!": .string, "true": .builtin]),
        HighlightingCase("cat <<'A' <<B\"B\" <<\\C <<-D\r\n$one\r\nA\r\n$(pwd)\r\nBB\r\n`pwd`\r\nC\r\n\t\\$skip $yes\r\n\tD\r\nexit", ["$one": .string, "$(pwd)": .string, "`pwd`": .string, "\t\\$skip ": .string, "$yes": .variable, "exit": .builtin]),
        HighlightingCase("cat <<E\n${name:-$(printf '%s' 2)}\nlast\nE\npwd", ["name": .variable, "printf": .builtin, "2": .number, "\nlast": .string, "pwd": .builtin]),
        HighlightingCase("cat <<$'END'\n$skip\nEND\necho ok", ["$skip": .string, "echo": .builtin]),
        HighlightingCase("cat <<$'END\\x21'\n$skip\nEND!\npwd", ["$skip": .string, "END!": .string, "pwd": .builtin]),
        HighlightingCase("cat <<$(printf abc)\n$active\n$(printf abc)\npwd", ["$(printf abc)": .string, "$active": .variable, "pwd": .builtin]),
        HighlightingCase("cat <<END\nprefix\\\nEND\n$active\nE\\\nND\npwd", ["prefix\\\nEND\n": .string, "$active": .variable, "E\\\nND": .string, "pwd": .builtin]),
        HighlightingCase("cat <<OUTER\n$(cat <<'INNER'\n$skip\nINNER\nprintf 4) $yes\nOUTER\npwd", ["$skip": .string, "printf": .builtin, "4": .number, "$yes": .variable, "pwd": .builtin]),
        HighlightingCase("cat <<E\n$(printf 4\nE\npwd", ["printf": .builtin, "4": .number, "pwd": .builtin])
    ])
    func heredocs(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Unfinished input retains tokens through the last available character", arguments: [
        HighlightingCase("echo \"x `printf 17", ["`": .operator, "printf": .builtin, "17": .number]),
        HighlightingCase("echo \"x ${name:-$((count+2", ["name": .variable, "$((": .operator, "count": .variable, "2": .number]),
        HighlightingCase("cat <<END\ncafé\n$name", ["café\n": .string, "$name": .variable])
    ])
    func unfinished(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Nested substitutions bound scope growth and resume scanning at the end")
    func deeplyNested() throws {
        let start = String(repeating: "${a:-", count: 256)
        let end = String(repeating: "}", count: 256)
        let source = "echo \"\(start)$(printf 1)\(end) tail\"; pwd"
        let code = try HighlightingCase(source, [:]).highlighted(.bash)
        #expect(code.tokens.map(\.scopes.count).max() == 18)
        #expect(code.tokens.suffix(3).map { String(source[$0.range]) } == [" tail\"", ";", "pwd"])
        #expect(code.tokens.last?.scopes == ["source.bash", "builtin"])
    }
}
