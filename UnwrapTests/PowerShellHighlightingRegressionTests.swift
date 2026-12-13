//
//  PowerShellHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("PowerShell highlighting")
struct PowerShellHighlightingRegressionTests {
    @Test("Pipeline expressions can begin with cmdlets after control flow keywords", arguments: [
        HighlightingCase("foreach ($f in Get-ChildItem -Path .) { Write-Host $f }", ["Get-ChildItem": .function, "Write-Host": .function]),
        HighlightingCase("foreach ($l IN Get-Content $p) { $l }", ["Get-Content": .function]),
        HighlightingCase("throw Get-Error", ["Get-Error": .function]),
        HighlightingCase("exit Get-Status", ["Get-Status": .function]),
        HighlightingCase("Write-Host in Get-ChildItem", ["in": .identifier, "Get-ChildItem": .identifier])
    ])
    func commandAfterKeyword(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }

    @Test("Here-strings close only at the beginning of a line", arguments: [
        HighlightingCase("@\"\r\nmail \"@host\r\n  \"@\r\n# text\r\n\"@ | Out-String", [
            "@\"\r\nmail \"@host\r\n  \"@\r\n# text\r\n\"@": .string, "Out-String": .function
        ]),
        HighlightingCase("@' \n'@; return", ["@' \n'@": .string, "return": .keyword]),
        HighlightingCase("@'\nIt's '@me' # literal\n'@; $next", [
            "@'\nIt's '@me' # literal\n'@": .string, "$next": .variable
        ]),
        HighlightingCase("@\"\nC:\\logs\\\n\"@ # end", ["@\"\nC:\\logs\\\n\"@": .string, "# end": .comment]),
        HighlightingCase("@'\npartial '@ with no footer", ["@'\npartial '@ with no footer": .string]),
        HighlightingCase("@'invalid'\nGet-Date", ["Get-Date": .function])
    ])
    func hereStrings(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }

    @Test("Literal and expandable strings preserve quoting, escapes and subexpressions", arguments: [
        HighlightingCase("'can''t\n# literal' # comment", ["'can''t\n# literal'": .string, "# comment": .comment]),
        HighlightingCase(#"Write-Output "a ""quoted"" `"word`"""#, [#""a ""quoted"" `"word`"""#: .string]),
        HighlightingCase(#""now $(Get-Date -Format "HH:mm")!" # time"#, [
            "\"now ": .string, "$(": .operator, "Get-Date": .function, "-Format": .attribute,
            #""HH:mm""#: .string, ")": .operator, "!\"": .string, "# time": .comment
        ]),
        HighlightingCase(#""$(Get-Date <# skip ) #> -Format "d")"; return"#, [
            "\"": .string, "$(": .operator, "Get-Date": .function, "<# skip ) #>": .comment,
            "-Format": .attribute, #""d""#: .string, ")": .operator, "return": .keyword
        ]),
        HighlightingCase("“a\r\n# b” + ‘it’’s’", ["“a\r\n# b”": .string, "‘it’’s’": .string]),
        HighlightingCase("Write-Host `#literal; $after # end", ["$after": .variable, "# end": .comment]),
        HighlightingCase("cmd /c --% echo $HOME # literal\r\nreturn", [
            "--%": .operator, "echo $HOME # literal": .string, "return": .keyword
        ]),
        HighlightingCase("\"unterminated\n# still text`", ["\"unterminated\n# still text`": .string])
    ])
    func strings(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }

    @Test("Variable names use PowerShell scopes, escapes, automatic names and splatting", arguments: [
        HighlightingCase("$script:総計 = $global:café + $using:inputValue", [
            "$script:総計": .variable, "$global:café": .variable, "$using:inputValue": .variable
        ]),
        HighlightingCase("$env:Path.Split(';')", ["$env:Path": .variable, "Split": .function]),
        HighlightingCase("${a`}b} + ${env:ProgramFiles(x86)}", [
            "${a`}b}": .variable, "${env:ProgramFiles(x86)}": .variable
        ]),
        HighlightingCase("${variable still open", ["${variable still open": .variable]),
        HighlightingCase("$ok? = $?; $^; $$; $LASTEXITCODE", [
            "$ok?": .variable, "$?": .builtin, "$^": .builtin, "$$": .builtin, "$LASTEXITCODE": .builtin
        ]),
        HighlightingCase("$PSScriptRoot; $PSItem; $Matches; $PSBoundParameters; $TrUe", [
            "$PSScriptRoot": .builtin, "$PSItem": .builtin, "$Matches": .builtin, "$PSBoundParameters": .builtin, "$TrUe": .builtin
        ]),
        HighlightingCase("$ErrorActionPreference = 'Stop'; $PSStyle.Reset; ${VerbosePreference}", [
            "$ErrorActionPreference": .builtin, "$PSStyle": .builtin, "Reset": .property, "${VerbosePreference}": .builtin
        ]),
        HighlightingCase("Invoke-Command @params -ArgumentList @args", [
            "@params": .variable, "@args": .builtin, "-ArgumentList": .attribute
        ]),
        HighlightingCase("$x = $(Get-Date); $y = @(1,2); $z = @{ Name = 'test' }", [
            "$(": .operator, "@(": .operator, "@{": .operator, "Name": .property
        ])
    ])
    func variables(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }

    @Test("Operators have boundaries distinct from parameters, properties and variables", arguments: [
        HighlightingCase("$count-1; $value--; $a-eq$b", [
            "$count": .variable, "-": .operator, "1": .number, "$value": .variable, "--": .operator, "$a": .variable, "-eq": .operator
        ]),
        HighlightingCase("$_.Count-ge10 -and $_.Name -cNotMatch 'a'", [
            "Count": .property, "-ge": .operator, "10": .number, "-and": .operator, "-cNotMatch": .operator
        ]),
        HighlightingCase("$name -iNotIn $names -OR $name -clike 'a*'", [
            "-iNotIn": .operator, "-OR": .operator, "-clike": .operator
        ]),
        HighlightingCase("$mask -band (1 -shl 3) -bxor (-bnot $flag)", [
            "-band": .operator, "-shl": .operator, "-bxor": .operator, "-bnot": .operator
        ]),
        HighlightingCase("'{0}' -f (($s -csplit ',') -join ';' -ireplace 'a','b')", [
            "-f": .operator, "-csplit": .operator, "-join": .operator, "-ireplace": .operator
        ]),
        HighlightingCase("$x ??= ${obj}?.Value ?? ${list}?[0]", [
            "??=": .operator, "?.": .operator, "Value": .property, "??": .operator, "?[": .operator
        ]),
        HighlightingCase("Get-Item . 2>&1 | Out-File -FilePath log.txt", [
            "2>&1": .operator, "|": .operator, "-FilePath": .attribute
        ]),
        HighlightingCase("Get-Date -f 'yyyy'; $x = -not $false", [
            "-f": .attribute, "-not": .operator, "$false": .builtin
        ]),
        HighlightingCase("1..10 | ForEach-Object { $_ * 1.5GB + 1ulKB + 0xFFu }", [
            "1": .number, "..": .operator, "10": .number, "1.5GB": .number, "1ulKB": .number, "0xFFu": .number
        ])
    ])
    func operators(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }

    @Test("Commands, declarations, types and members respect their context", arguments: [
        HighlightingCase("#Requires -Version 7.4\r\n#RequiresMore is a comment", [
            "#Requires": .directive, "-Version": .attribute, "7.4": .number, "#RequiresMore is a comment": .comment
        ]),
        HighlightingCase("Get-Process -Name my-app | stop-process -Force:$false", [
            "Get-Process": .function, "-Name": .attribute, "my-app": .identifier, "stop-process": .function, "-Force": .attribute, "$false": .builtin
        ]),
        HighlightingCase("ConvertTo-Json -InputObject $data -Depth 4 -Compress", [
            "ConvertTo-Json": .function, "-InputObject": .attribute, "-Depth": .attribute, "-Compress": .attribute
        ]),
        HighlightingCase("Invoke-RestMethod -Uri $url -Headers $headers | ConvertFrom-Json", [
            "Invoke-RestMethod": .function, "-Uri": .attribute, "-Headers": .attribute, "ConvertFrom-Json": .function
        ]),
        HighlightingCase("function Find-User { process { $PSItem } clean { } }; Find-User", [
            "Find-User": .function, "process": .keyword, "clean": .keyword
        ]),
        HighlightingCase("gci -Recurse | where { $_.Extension -eq '.ps1' }", [
            "gci": .function, "-Recurse": .attribute, "where": .function
        ]),
        HighlightingCase("1..5 | ? { $_ % 2 } | % { $_ + 1 }", ["?": .function, "%": .function, "$_": .builtin]),
        HighlightingCase("Write-Output if class end; $size = 9 % 2", [
            "if": .identifier, "class": .identifier, "end": .identifier, "%": .operator
        ]),
        HighlightingCase("<# note #> Get-Location; Write-Host hello#world # note", [
            "Get-Location": .function, "hello#world": .identifier, "# note": .comment
        ]),
        HighlightingCase("using namespace System.IO\n[Dictionary[string, int]]::new()", [
            "namespace": .keyword, "Dictionary": .className, "string": .className, "int": .className, "new": .function
        ]),
        HighlightingCase("class Example { hidden static [int] $Id }", [
            "Example": .className, "hidden": .keyword, "static": .keyword, "int": .className
        ]),
        HighlightingCase("[CmdletBinding()] param([Parameter(Mandatory=$true)][string[]]$Names)", [
            "CmdletBinding": .attribute, "param": .keyword, "Parameter": .attribute, "Mandatory": .property, "string": .className
        ]),
        HighlightingCase("[System.IO.File]::ReadAllText($path); [DateTime]::Now", [
            "System.IO.File": .className, "::": .operator, "ReadAllText": .function, "DateTime": .className, "Now": .property
        ]),
        HighlightingCase("$item.Class; $item.End(); $item.Process", [
            "Class": .property, "End": .function, "Process": .property
        ]),
        HighlightingCase("<# Get-Date #>\r\nGet-Date -Format 'o' # current", [
            "<# Get-Date #>": .comment, "Get-Date": .function, "-Format": .attribute, "# current": .comment
        ])
    ])
    func commands(_ sample: HighlightingCase) throws {
        try sample.check(.powershell)
    }
}
