//
//  MarkdownHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Markdown highlighting")
struct MarkdownHighlightingRegressionTests {
    @Test("Quoted paragraphs keep inline spans across soft line breaks", arguments: [
        HighlightingCase("> This is *really\n> important* text", ["*really\n> important*": .italic, ">": .keyword]),
        HighlightingCase("> A **strong\r\n> word**", ["**strong\r\n> word**": .bold]),
        HighlightingCase("> Use `a\n> b` and `c`", ["`a\n> b`": .code, "`c`": .code]),
        HighlightingCase("> `\u{301}a\n> b` and *next*", ["`\u{301}a\n> b`": .code, "*next*": .italic]),
        HighlightingCase("> > **bold\n> > here**", ["**bold\n> > here**": .bold])
    ])
    func quotedSoftBreaks(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("A change of quote depth or a blank quote ends the paragraph", arguments: [
        "> *first\n>\n> second*", "> *first\n> > second*", "> *first\n> # Heading\n> second*"
    ])
    func separateQuotedBlocks(_ source: String) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.markdown)
        #expect(!code.tokens.contains { $0.kind == .italic })
        #expect(code.tokens.filter { source[$0.range] == ">" }.count == 3)
    }

    @Test("Block markers take precedence over inline delimiters", arguments: [
        HighlightingCase("   ## Café **title**\r\n# After", ["## Café **title**": .title, "# After": .title]),
        HighlightingCase("######\tHeader\n#", ["######\tHeader": .title, "#": .title]),
        HighlightingCase("Résumé\r\n===\r\n\r\n二\r\n---", ["Résumé\r\n===": .title, "二\r\n---": .title]),
        HighlightingCase("    **literal**\n    # code\n\n# Heading", ["    **literal**\n    # code": .code, "# Heading": .title]),
        HighlightingCase("\t*example*\nplain *text*", ["\t*example*": .code, "*text*": .italic]),
        HighlightingCase("* one\n* **two**\n1. three", ["*": .keyword, "**two**": .bold, "1.": .keyword]),
        HighlightingCase("> ## Quoted\n> *body*", [">": .keyword, "## Quoted": .title, "*body*": .italic]),
        HighlightingCase("*unclosed\n# Heading\n*valid*", ["# Heading": .title, "*valid*": .italic])
    ])
    func blocks(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Continuation indentation belongs to each individual list item", arguments: [
        HighlightingCase("- ```swift\n  # inside\n- **Next**\n\n# After", ["```swift\n  # inside": .code, "**Next**": .bold, "# After": .title]),
        HighlightingCase("1. ~~~\n   # inside\n2. Next\n\n# After", ["~~~\n   # inside": .code, "2.": .keyword, "# After": .title]),
        HighlightingCase("> - ```\n>   # inside\n> - *next*", ["```\n>   # inside": .code, "*next*": .italic]),
        HighlightingCase("- One\n  - Two\n\n    - **Three**\n      - *Four*", ["**Three**": .bold, "*Four*": .italic]),
        HighlightingCase("- One\n  - Two\n    ```\n    # inside\n    ```\n    **end**", ["```\n    # inside\n    ```": .code, "**end**": .bold]),
        HighlightingCase("- Install\n\n      # code\n      **literal**\n\n- *done*", ["      # code\n      **literal**": .code, "*done*": .italic]),
        HighlightingCase("- First\n\n    **nested**\n\nPlain\n\n    **code**", ["**nested**": .bold, "    **code**": .code])
    ])
    func lists(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Setext underlines need a matching container", arguments: [
        HighlightingCase("> Arrows\n> ======\n\n> **next**", ["Arrows\n> ======": .title, "**next**": .bold]),
        HighlightingCase("> > Café\r\n> > ----", ["Café\r\n> > ----": .title]),
        HighlightingCase("- Title\n  ------", ["Title\n  ------": .title]),
        HighlightingCase("- **Item**\n---\n# Next", ["**Item**": .bold, "# Next": .title])
    ])
    func setext(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Fences close with the same marker, enough repetitions and only trailing whitespace", arguments: [
        HighlightingCase("````md\n```\n# literal\n`````\n# Next", ["````md\n```\n# literal\n`````": .code, "# Next": .title]),
        HighlightingCase("  ~~~~swift\r\n~~~\r\n   ~~~~\t\r\n*end*", ["~~~~swift\r\n~~~\r\n   ~~~~\t": .code, "*end*": .italic]),
        HighlightingCase("```\n```more\n**inside**\n```", ["```\n```more\n**inside**\n```": .code]),
        HighlightingCase("~~~\n```\n    ~~~\n# inside\n~~~\n# end", ["~~~\n```\n    ~~~\n# inside\n~~~": .code, "# end": .title]),
        HighlightingCase("````\n```\n**unfinished**\n", ["````\n```\n**unfinished**\n": .code]),
        HighlightingCase("```inline``` and **text**", ["```inline```": .code, "**text**": .bold])
    ])
    func fences(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Inline code has matching runs and ignores markup and escapes inside", arguments: [
        HighlightingCase("Use ```a `` b ` c``` here", ["```a `` b ` c```": .code]),
        HighlightingCase("Use `a `` b` and *ok*", ["`a `` b`": .code, "*ok*": .italic]),
        HighlightingCase("Use ``a\r\n**b**``", ["``a\r\n**b**``": .code]),
        HighlightingCase(#"\`literal\` then `c:\`"#, [#"`c:\`"#: .code]),
        HighlightingCase("Use ``incomplete and `good`", ["`good`": .code]),
        HighlightingCase("Use `incomplete\n\n`next`", ["`next`": .code])
    ])
    func codeSpans(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Emphasis respects escapes, whitespace, Unicode words and nested delimiters", arguments: [
        HighlightingCase(#"*inside \* still*"#, [#"*inside \* still*"#: .italic]),
        HighlightingCase(#"**inside \*\* still**"#, [#"**inside \*\* still**"#: .bold]),
        HighlightingCase(#"\\_real_ and __also__"#, ["_real_": .italic, "__also__": .bold]),
        HighlightingCase("café_à_中文 and _voilà_", ["_voilà_": .italic]),
        HighlightingCase("***strong***, then *simple*", ["***strong***": .bold, "*simple*": .italic]),
        HighlightingCase("*one **two** three*", ["*one **two** three*": .italic]),
        HighlightingCase("*one**two**three*", ["*one**two**three*": .italic]),
        HighlightingCase("**one*two*three**", ["**one*two*three**": .bold]),
        HighlightingCase("**one *two***", ["**one *two***": .bold]),
        HighlightingCase("*one `2 * 3` three*", ["*one `2 * 3` three*": .italic]),
        HighlightingCase("2 * 3 * 4 and **bold**", ["**bold**": .bold]),
        HighlightingCase("*first\r\nsecond* then a*b*c", ["*first\r\nsecond*": .italic, "*b*": .italic])
    ])
    func emphasis(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Comments and link destinations shield punctuation", arguments: [
        HighlightingCase("<!--\n# hidden\n**hidden**\n-->\n# Title", ["<!--\n# hidden\n**hidden**\n-->": .comment, "# Title": .title]),
        HighlightingCase("A <!-- *hidden* --> **shown**", ["<!-- *hidden* -->": .comment, "**shown**": .bold]),
        HighlightingCase("[**Docs**](https://example.org/a_(b))", ["**Docs**": .bold, "https://example.org/a_(b)": .string]),
        HighlightingCase(#"![Photo](image.png "My photo")"#, ["image.png": .string, #""My photo""#: .string]),
        HighlightingCase("See <https://example.org/*x*>", ["<https://example.org/*x*>": .string]),
        HighlightingCase("<name+tag@example.com> or <*local*@host>", ["<name+tag@example.com>": .string, "<*local*@host>": .string])
    ])
    func destinations(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Raw HTML and reference destinations keep markup literal", arguments: [
        HighlightingCase("Text\n\n<div>\n# raw\n</div>\n\n# After", ["<div>\n# raw\n</div>": .code, "# After": .title]),
        HighlightingCase("<section id='a'>\n\n# Markdown\n\n</section>", ["<section id='a'>": .code, "# Markdown": .title, "</section>": .code]),
        HighlightingCase("<pre>\n# not title\n**hello**\n</pre>\n# Outside", ["<pre>\n# not title\n**hello**\n</pre>": .code, "# Outside": .title]),
        HighlightingCase("<PRE lang='md'>\n*hello*\n</pre>\n*world*", ["<PRE lang='md'>\n*hello*\n</pre>": .code, "*world*": .italic]),
        HighlightingCase("See [syntax][s].\n\n[s]: https://host/*foo*/hello \"Hello\"\n\n# End", ["https://host/*foo*/hello": .string, "\"Hello\"": .string, "# End": .title]),
        HighlightingCase("[x]: <a *b* c>\n[y]: file_(a).txt", ["<a *b* c>": .string, "file_(a).txt": .string]),
        HighlightingCase("Malformed [x]: *normal* and [link](url)", ["*normal*": .italic, "url": .string])
    ])
    func literalBlocks(_ sample: HighlightingCase) throws {
        try sample.check(.markdown)
    }

    @Test("Plain text, escaped markers and unmatched runs stay unstyled", arguments: [
        "seven_days_later and 中_文_字", "a__b__c", "2 * 3 * 4", "a * b* and *c * d", "<a@@b> <x@y.> <a@-b.com>",
        "***\n___\n* * *", "#tag\n####### Too deep", ##"\*literal\* \_literal\_ \# literal"##,
        #"\`literal\`"#, "Use ```` in a sentence", "Use `a``", "*open\n\nclose*"
    ])
    func plain(_ source: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.markdown)
        #expect(result.tokens.isEmpty)
    }

    @Test("Long unmatched runs cannot match themselves")
    func unmatchedBackticks() throws {
        let source = "Use " + String(repeating: "`", count: 4_096)
        let result = try HighlightingCase(source, [:]).highlighted(.markdown)
        #expect(result.tokens.count == 0)
    }
}
