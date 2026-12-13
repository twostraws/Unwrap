//
//  PHPHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@MainActor
@Suite("PHP syntax highlighting")
struct PHPHighlightingRegressionTests {
    @Test("PHP tags and comments respect template boundaries", arguments: [
        HighlightingCase("<?PHP\r\necho 42; ?>", ["<?PHP": .tag, "echo": .keyword, "?>": .tag]),
        HighlightingCase("<p title=\"<?= $title ?>\">don't</p><?php echo $body;",
                         ["<?=": .tag, "$title": .variable, "?>": .tag, "<?php": .tag, "$body": .variable]),
        HighlightingCase("<?php // done ?># text <?= $x ?>", ["// done ": .comment, "# text ": .plain, "$x": .variable]),
        HighlightingCase("<?php # done ?><?= 42 ?>", ["# done ": .comment, "<?=": .tag, "42": .number]),
        HighlightingCase("/* ?> */ echo '<?= $x ?>';", ["/* ?> */": .comment, "'<?= $x ?>'": .string]),
        HighlightingCase("#[Route('/')] # note\r\nfunction handle() {}", ["Route": .attribute, "# note": .comment, "handle": .function])
    ])
    func templates(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("Attributes, named arguments and declarations retain their context", arguments: [
        HighlightingCase("#[Route(path: '/home', methods: ['GET', 'POST']), Cache] final class Home {}",
                         ["#[": .attribute, "Route": .attribute, "path": .property, "methods": .property, "'POST'": .string,
                          "Cache": .attribute, "final": .keyword, "Home": .className]),
        HighlightingCase(#"#[\App\Meta(Handler::class)] #[Override] public function run() {}"#,
                         ["Meta": .attribute, "Handler": .className, "class": .keyword, "Override": .attribute, "run": .function]),
        HighlightingCase("#[Missing\nclass Following {}", ["Missing": .attribute, "class": .keyword, "Following": .className]),
        HighlightingCase("send(to: $user, match: true, from: $me);",
                         ["to": .property, "match": .property, "true": .boolean, "from": .property]),
        HighlightingCase("match ($x) { default => null }; $x ? name : other;",
                         ["match": .keyword, "default": .keyword, "null": .keyword, "name": .identifier]),
        HighlightingCase("readonly class record { public private(set) string $name; }",
                         ["readonly": .keyword, "record": .className, "private(set)": .keyword, "string": .builtin]),
        HighlightingCase("public string $title { get => __PROPERTY__; set { $this->title = $value; } }",
                         ["get": .keyword, "__PROPERTY__": .builtin, "set": .keyword, "title": .property]),
        HighlightingCase("public protected(set) string $name { final get => $this->name; set(string $value) => trim($value); }",
                         ["protected(set)": .keyword, "get": .keyword, "set": .keyword, "trim": .function]),
        HighlightingCase("function update() { set($value); }", ["set": .function]),
        HighlightingCase("$map = [get => true, set => false];", ["get": .identifier, "set": .identifier]),
        HighlightingCase("enum State: string { case Active = 'yes'; case Idle = 'no'; }",
                         ["State": .className, "Active": .property, "Idle": .property]),
        HighlightingCase("$filter = function (int $value): bool { return $value > 0; };",
                         ["int": .builtin, "bool": .builtin, "return": .keyword]),
        HighlightingCase("class Lookup { public function &match() {} }", ["match": .function]),
        HighlightingCase("FUNCTION convert(INT|float $value, ?object $input): mixed {}",
                         ["FUNCTION": .keyword, "convert": .function, "INT": .builtin, "float": .builtin, "object": .builtin, "mixed": .builtin]),
        HighlightingCase("function stop(iterable $items, bool $all): never {}",
                         ["iterable": .builtin, "bool": .builtin, "never": .builtin])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("Variables, members, calls and operators use PHP rules", arguments: [
        HighlightingCase("$request?->user()?->name ?? null", ["?->": .operator, "user": .function, "name": .property, "??": .operator]),
        HighlightingCase("$this->match()->readonly; $obj?->class;", ["$this": .builtin, "match": .function, "readonly": .property, "class": .property]),
        HighlightingCase("$obj->private(set);", ["private": .function, "set": .identifier]),
        HighlightingCase("User::from($id); Status::Active; User::class", ["from": .function, "Active": .property, "class": .keyword]),
        HighlightingCase("service::make(); self::run();", ["service": .className, "make": .function, "self": .builtin, "run": .function]),
        HighlightingCase("class Filter { function match() { yield from $this->items; } }",
                         ["match": .function, "from": .keyword, "items": .property]),
        HighlightingCase(#"$user = new User(); $clock = new \App\Clock();"#, ["User": .className, "Clock": .className]),
        HighlightingCase(#"use App\Match\Filter; \App\list();"#, ["Match": .className, "Filter": .className, "list": .function]),
        HighlightingCase("$_GET['x'] ?? $_get ?? $_SERVER['x']; $GLOBALS['x'];",
                         ["$_GET": .builtin, "$_get": .variable, "$_SERVER": .builtin, "$GLOBALS": .builtin]),
        HighlightingCase("$$café = $日本語;", ["$": .operator, "$café": .variable, "$日本語": .variable]),
        HighlightingCase("@file_get_contents(__DIR__ . '/index.php');", ["@": .operator, "file_get_contents": .function, "__DIR__": .builtin]),
        HighlightingCase("$log .= __method__ . ':' . __LINE__;", [".=": .operator, "__method__": .builtin, "__LINE__": .builtin]),
        HighlightingCase("echo PHP_VERSION . PHP_EOL; echo php_version;", ["PHP_VERSION": .builtin, "PHP_EOL": .builtin, "php_version": .identifier]),
        HighlightingCase("$a <=> $b; $a <> $b; $a |> trim(...);", ["<=>": .operator, "<>": .operator, "|>": .operator, "...": .operator]),
        HighlightingCase("0o755 + 1_000 + .5 + 42. + 1.e-3;", ["0o755": .number, "1_000": .number, ".5": .number, "42.": .number, "1.e-3": .number])
    ])
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }

    @Test("Quoted strings, heredocs and nowdocs end at PHP delimiters", arguments: [
        HighlightingCase("echo 'one\r\ntwo'; return 1;", ["'one\r\ntwo'": .string, "return": .keyword]),
        HighlightingCase("echo \"one\n\\\"two\\\"\"; return 2;", ["\"one\n\\\"two\\\"\"": .string, "return": .keyword]),
        HighlightingCase(#"echo "Hello {$user["name"]}!"; $next = 1;"#,
                         [#""Hello "#: .string, "{": .operator, "$user": .variable, #""name""#: .string,
                          "}": .operator, #"!""#: .string, "$next": .variable]),
        HighlightingCase(#"echo B"hello", b'It\'s fine';"#, [#"B"hello""#: .string, #"b'It\'s fine'"#: .string]),
        HighlightingCase("$sql = <<<SQL\nSELECT '$id' # text\nSQL;\nreturn $sql;",
                         ["<<<SQL\nSELECT '": .string, "$id": .variable, "' # text\nSQL": .string, "return": .keyword]),
        HighlightingCase("send(<<<'END'\r\n  $x ?>\r\n  END, false);",
                         ["<<<'END'\r\n  $x ?>\r\n  END": .string, "false": .boolean]),
        HighlightingCase("[<<< \"TXT\"\n  TXT_MORE\n  txt\n  TXT, 1];",
                         ["<<< \"TXT\"\n  TXT_MORE\n  txt\n  TXT": .string, "1": .number]),
        HighlightingCase("echo <<<Été\nété\nÉté;", ["<<<Été\nété\nÉté": .string]),
        HighlightingCase("echo b<<<TXT\n\tfoo\n\tTXT . tail;", ["b<<<TXT\n\tfoo\n\tTXT": .string, "tail": .identifier]),
        HighlightingCase("echo <<<OPEN\n# unfinished\n$body", ["<<<OPEN\n# unfinished\n": .string, "$body": .variable]),
        HighlightingCase("echo <<< BAD HEADER\nreturn 1;", ["return": .keyword, "1": .number]),
        HighlightingCase("$x = 1 << 3; echo <<<E\nE;", ["<<": .operator, "3": .number, "<<<E\nE": .string])
    ])
    func strings(_ sample: HighlightingCase) throws {
        try sample.check(.php)
    }
}
