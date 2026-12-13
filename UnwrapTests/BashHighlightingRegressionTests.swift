//
//  BashHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Bash highlighting")
struct BashHighlightingRegressionTests {
    @Test("A leading subshell can be followed by redirects or a pipeline", arguments: [
        "out=$((cd /tmp && ls) 2>&1)", "((cd /tmp && ls) | cat)",
        "out=\"$((cd '/tmp/)' && pwd) | cat)\"", "out=$((cd /tmp && echo \")\") 2>&1)",
        "out=$((cd /tmp && (pwd)) 2>&1)"
    ])
    func leadingSubshell(_ command: String) throws {
        let source = command + "\n# note\nif true; then echo yes; fi\ncat <<END\ntext\nEND"
        let code = try HighlightingCase(source, [:]).highlighted(.bash)
        let command = try #require(code.tokens.first { source[$0.range] == "cd" })
        #expect(command.kind == .builtin)
        let condition = try #require(code.tokens.first { source[$0.range] == "if" })
        #expect(condition.kind == .keyword)
        #expect(!condition.scopes.contains("interpolation"))
        #expect(try code.tokenKind(for: "# note") == .comment)
        #expect(try code.tokenKind(for: "text") == .string)
    }

    @Test("Genuine arithmetic keeps nested parentheses and command substitutions", arguments: [
        "value=$((a * (b + 1)))", "((a = (b + 1)))", "value=$((a + $(echo 1)))",
        "value=$((a +\n  (b * 2)))", "value=$((a + $(echo ')')))"
    ])
    func realArithmetic(_ source: String) throws {
        try HighlightingCase(source + "\nif true; then echo ok; fi", ["a": .variable, "if": .keyword]).check(.bash)
    }

    @Test("Only an unquoted # at the start of a word introduces a comment", arguments: [
        HighlightingCase("#!/usr/bin/env bash\r\nset -eu # strict", ["#!/usr/bin/env bash": .comment, "set": .builtin, "# strict": .comment]),
        HighlightingCase("printf %s https://example.org/#intro && echo done # end", ["&&": .operator, "echo": .builtin, "# end": .comment]),
        HighlightingCase(##"echo \#literal and\ #more; printf '%s' ok"##, ["printf": .builtin, "'%s'": .string]),
        HighlightingCase("tag=#blue; echo ${tag#\\#} # strip prefix", ["tag": .variable, "echo": .builtin, "# strip prefix": .comment]),
        HighlightingCase("echo x;# trailing\r\necho café", ["# trailing": .comment, "café": .identifier])
    ])
    func comments(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Quote rules distinguish literal text, expansions and nested commands", arguments: [
        HighlightingCase("printf $'can\\'t\\n' \"$name\"", ["$'can\\'t\\n'": .string, "$name": .variable]),
        HighlightingCase("echo $\"translated\" 'a\\' # literal slash", ["$\"translated\"": .string, "'a\\'": .string, "# literal slash": .comment]),
        HighlightingCase("printf '%s' 'café\r\n# still literal' && pwd", ["'café\r\n# still literal'": .string, "pwd": .builtin]),
        HighlightingCase(#"echo "Hi, $name: ${msg:-welcome}!""#, [#""Hi, "#: .string, "$name": .variable, "${": .operator, "msg": .variable, ":-": .operator, "welcome": .string, "}": .operator, #"!""#: .string]),
        HighlightingCase(#"echo "now: `date +"%F"`!""#, ["`": .operator, "date": .identifier, "+": .identifier, #""%F""#: .string, #"!""#: .string]),
        HighlightingCase(#"echo "value=$(printf '%s' "$file") tail""#, ["$(": .operator, "printf": .builtin, "$file": .variable, #" tail""#: .string]),
        HighlightingCase(#"echo "${outer:-${inner:-"a}b"}}" "$@""#, ["outer": .variable, "inner": .variable, ":-": .operator, #""a}b""#: .string, "}": .operator, "$@": .variable]),
        HighlightingCase(#"echo ${text/foo/\}} && pwd"#, ["text": .variable, "/": .operator, "foo": .string, #"\}"#: .string, "}": .operator, "pwd": .builtin]),
        HighlightingCase("printf %s $1file $23 ${10} $! $$ $# $?", ["$1": .variable, "$2": .variable, "${10}": .variable, "$!": .variable, "$$": .variable, "$#": .variable, "$?": .variable]),
        HighlightingCase("echo \"first\n$other\n# inside\"; echo ${items[@]}", ["$other": .variable, "\n# inside\"": .string, "items": .variable, "[": .operator, "@": .operator, "]": .operator]),
        HighlightingCase("echo \"${name:-unfinished", ["${": .operator, "name": .variable, ":-": .operator, "unfinished": .string]),
        HighlightingCase("echo $'pending\\", ["$'pending\\": .string])
    ])
    func quoting(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Literal and escaped dollars never introduce variables")
    func escapedParameters() throws {
        let source = #"echo '$one' \$two "\$three + $four" $'\x24five' $ "$""#
        let code = try SyntaxHighlighter().highlight(source, language: .bash)
        let variables = code.tokens.filter { $0.kind == .variable }.map { String(source[$0.range]) }
        #expect(variables == ["$four"])
    }

    @Test("Assignments and command words use their shell context", arguments: [
        HighlightingCase("export PATH=\"$HOME/bin:$PATH\"", ["export": .builtin, "PATH": .variable, "$HOME": .variable, "$PATH": .variable]),
        HighlightingCase("IFS= read -r line", ["IFS": .variable, "read": .builtin, "line": .variable]),
        HighlightingCase("count=42; mask=0xFF; ratio=0.5", ["count": .variable, "42": .number, "0xFF": .number, "0.5": .number]),
        HighlightingCase("files[2]=main; echo \"${files[3]}\"", ["files": .variable, "2": .number, "=": .operator, "[": .operator, "3": .number, "]": .operator, "}": .operator]),
        HighlightingCase("verbs=(echo\nread\ndone)\npwd", ["echo": .identifier, "read": .identifier, "done": .identifier, "pwd": .builtin]),
        HighlightingCase("files=(one two); files+=(three); echo \"${#files[@]}\"", ["files": .variable, "+=": .operator, "${": .operator, "#": .operator, "[": .operator, "@": .operator, "]": .operator, "}": .operator]),
        HighlightingCase("function say-hi { local who=${1:-world}; printf '%s' \"$who\"; }", ["say-hi": .function, "local": .builtin, "who": .variable, "printf": .builtin]),
        HighlightingCase("for file in \"$@\"; do echo \"$file\"; done", ["file": .variable, "in": .keyword, "$@": .variable, "$file": .variable, "done": .keyword]),
        HighlightingCase("echo if then done read true", ["echo": .builtin, "if": .identifier, "then": .identifier, "done": .identifier, "read": .identifier, "true": .identifier]),
        HighlightingCase("type cat; readarray -t rows < input", ["type": .builtin, "cat": .identifier, "readarray": .builtin, "rows": .variable]),
        HighlightingCase("build-app() { cd \"$dir\" || return 1; }", ["build-app": .function, "cd": .builtin, "return": .builtin, "1": .number])
    ])
    func commands(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Conditionals, arithmetic and redirections have distinct operators", arguments: [
        HighlightingCase("test -r \"$file\" && printf '%s' ok\npwd", ["test": .builtin, "-r": .operator, "printf": .builtin, "pwd": .builtin]),
        HighlightingCase("if [[ -f $file && $n -ge 2 ]]; then echo yes; fi", ["[[": .operator, "-f": .operator, "-ge": .operator, "]]": .operator, "fi": .keyword]),
        HighlightingCase("[[ $branch =~ ^release-[0-9]+$ ]] && echo ok", ["=~": .operator, "^release-[0-9]+$": .regex, "echo": .builtin]),
        HighlightingCase("mask=$((16#FF << 2)); printf %d $mask", ["$((": .operator, "16#FF": .number, "<<": .operator, "))": .operator, "printf": .builtin]),
        HighlightingCase("echo $((123name + 0x1F))", ["123": .number, "name": .variable, "0x1F": .number]),
        HighlightingCase("(( count += 2#101 )); echo $count", ["count": .variable, "+=": .operator, "2#101": .number, "echo": .builtin]),
        HighlightingCase("read -r value <<< \"$input\"; echo ok", ["<<<": .operator, "$input": .variable, "echo": .builtin]),
        HighlightingCase("diff <(sort a) <(sort b) 2>&1 |& tee log", ["<(": .operator, ">&": .operator, "|&": .operator]),
        HighlightingCase("echo ok &>>output || exit 1", ["&>>": .operator, "exit": .builtin]),
        HighlightingCase("case $arg in -v) echo yes ;;& *) exit 2 ;; esac", ["case": .keyword, "in": .keyword, ";;&": .operator, ";;": .operator, "esac": .keyword])
    ])
    func operators(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }

    @Test("Here-documents start on the next line and end at a matching delimiter", arguments: [
        HighlightingCase("cat <<'EOF' | head # pipe\n# $HOME\nEOF suffix\nEOF\npwd", ["<<": .operator, "'EOF'": .string, "# pipe": .comment, "# $HOME\nEOF suffix": .string, "pwd": .builtin]),
        HighlightingCase("cat <<-\"END\"\r\n\tbonjour été\r\n\tEND\r\necho ok", ["<<-": .operator, "\tbonjour été": .string, "echo": .builtin]),
        HighlightingCase("cat <<A <<\\B\nfirst\nA\nsecond\nB\nexit", ["first": .string, "second": .string, "exit": .builtin]),
        HighlightingCase("cat <<END\nnot closed\n# content", ["not closed\n# content": .string]),
        HighlightingCase("cat <<'' <<END\n# payload\n\nsecond\nEND\necho ok", ["# payload": .string, "second": .string, "echo": .builtin]),
        HighlightingCase("cat <<EMPTY\nEMPTY\ntrue", ["EMPTY": .string, "true": .builtin])
    ])
    func hereDocuments(_ sample: HighlightingCase) throws {
        try sample.check(.bash)
    }
}
