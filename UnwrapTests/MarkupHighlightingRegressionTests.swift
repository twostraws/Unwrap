//
//  MarkupHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("HTML and XML highlighting")
struct MarkupHighlightingRegressionTests {
    @Test("The XML alias preserves child elements inside HTML text-only elements", arguments: [
        "title", "textarea", "style", "script"
    ])
    func explicitXML(element: String) throws {
        let highlighter = SyntaxHighlighter()
        let source = "<book><\(element)><i>Hi</i></\(element)></book>"
        let xml = try highlighter.highlight(source, languageIdentifier: " XML ")
        let html = try highlighter.highlight(source, languageIdentifier: "html")
        xml.validateRanges()
        html.validateRanges()
        #expect(xml.language == .markup)
        #expect(xml.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) } == ["book", element, "i", "i", element, "book"])
        #expect(html.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) } == ["book", element, element, "book"])
    }

    @Test("Punctuation and code-like words in text stay unstyled", arguments: [
        "It's \"true\" for 42 + 5 > 0. Call test()!",
        "1 < 2 && 3 > 2, A & B, @user, DOCTYPE",
        "&missing &#; &#x; &#-3; &#xZZ; &123; &bad name;"
    ])
    func plainText(_ source: String) throws {
        let result = try HighlightingCase(source, [:]).highlighted(.markup)
        #expect(result.tokens.isEmpty)
    }

    @Test("Named and numeric character references have distinct boundaries", arguments: [
        HighlightingCase("<p>It’s &lt;b&gt; &amp; &#169;&#xA0;</p>", [
            "&lt;": .builtin, "&gt;": .builtin, "&amp;": .builtin, "&#169;": .builtin, "&#xA0;": .builtin
        ]),
        HighlightingCase("<title>Use &copy; &#X41; <b> &nbsp;</title>", [
            "&copy;": .builtin, "&#X41;": .builtin, "&nbsp;": .builtin
        ]),
        HighlightingCase("<r>&local.name;&org:entry-1;</r>", [
            "&local.name;": .builtin, "&org:entry-1;": .builtin
        ])
    ])
    func references(_ sample: HighlightingCase) throws {
        try sample.check(.markup)
    }

    @Test("Attributes and values respect HTML and XML boundaries", arguments: [
        HighlightingCase("<input type=text disabled data-id=123 aria-checked=false>", [
            "type": .attribute, "text": .string, "disabled": .attribute, "data-id": .attribute,
            "123": .string, "aria-checked": .attribute, "false": .string
        ]),
        HighlightingCase("<a href = https://example.org/a/b?q=x&lang=en#top target=_blank>", [
            "https://example.org/a/b?q=x&lang=en#top": .string, "target": .attribute, "_blank": .string
        ]),
        HighlightingCase("<my-card @click.stop='open' :class=\"theme\" v-on:key.up=\"next\">", [
            "my-card": .tag, "@click.stop": .attribute, ":class": .attribute, "v-on:key.up": .attribute
        ]),
        HighlightingCase("<章:節.一 xmlns:章='urn:book' xml:lang='ja' 設定.値='青'/>", [
            "章:節.一": .tag, "xmlns:章": .attribute, "xml:lang": .attribute, "設定.値": .attribute, "'青'": .string
        ]),
        HighlightingCase("<div title='first\r\nsecond > third' hidden>", [
            "'first\r\nsecond > third'": .string, "hidden": .attribute
        ]),
        HighlightingCase(#"<a data-path="C:\tmp\" href='next'>Go</a>"#, [
            #""C:\tmp\""#: .string, "href": .attribute, "'next'": .string
        ]),
        HighlightingCase("<div data-html=\"<i> &amp; <!-- text -->\" true false>", [
            "\"<i> &amp; <!-- text -->\"": .string, "true": .attribute, "false": .attribute
        ])
    ])
    func attributes(_ sample: HighlightingCase) throws {
        try sample.check(.markup)
    }

    @Test("Declarations, comments and literal sections are distinct from ordinary tags", arguments: [
        HighlightingCase("<!doctype html><html lang=en>", ["doctype": .keyword, "html": .tag, "en": .string]),
        HighlightingCase("<?xml version='1.0' encoding=\"UTF-8\"?><root/>", [
            "xml": .directive, "version": .attribute, "encoding": .attribute, "\"UTF-8\"": .string, "root": .tag
        ]),
        HighlightingCase("<?xml-stylesheet type='text/css' href='a.css'?>", [
            "xml-stylesheet": .directive, "type": .attribute, "'text/css'": .string, "href": .attribute
        ]),
        HighlightingCase("<!DOCTYPE doc [<!ENTITY hello '<b>Hi</b>'>]><doc>&hello;</doc>", [
            "DOCTYPE": .keyword, "ENTITY": .keyword, "'<b>Hi</b>'": .string, "doc": .tag, "&hello;": .builtin
        ]),
        HighlightingCase("<![CDATA[let a = 1 < 2;\r\n<fake/> &amp;]]><real/>", [
            "<![CDATA[let a = 1 < 2;\r\n<fake/> &amp;]]>": .string, "real": .tag
        ]),
        HighlightingCase("<svg><script>\r\n<![CDATA[if (x<y) foo()]]></script></svg>", [
            "<![CDATA[if (x<y) foo()]]>": .string
        ]),
        HighlightingCase("<!-- don't <show/>\r\nthis --><ok/>", [
            "<!-- don't <show/>\r\nthis -->": .comment, "ok": .tag
        ])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.markup)
    }

    @Test("Embedded code uses its own grammar within the matching element", arguments: [
        HighlightingCase("你好\r\n<ScRiPt type=module>const π = a<b ? '<x/>' : 0;</SCRIPT ><p>", [
            "const": .keyword, "<": .operator, "'<x/>'": .string, "SCRIPT": .tag, "p": .tag
        ]),
        HighlightingCase("<style>.card { color: red; }</style><br>", [
            ".card": .selector, "color": .property, "br": .tag
        ]),
        HighlightingCase("<script type='application/ld+json'>{\"name\":\"A\"}</script>", [
            "\"name\"": .property, "\"A\"": .string
        ]),
        HighlightingCase("<script TYPE=' APPLICATION/JSON; charset=utf-8 '>{\"id\":42}</script>", [
            "\"id\"": .property, "42": .number
        ]),
        HighlightingCase("<script>const x = '</scripture>'; // comment</script><p>", [
            "'</scripture>'": .string, "// comment": .comment, "p": .tag
        ])
    ])
    func embeddedCode(_ sample: HighlightingCase) throws {
        try sample.check(.markup)
    }

    @Test("Only real tag names are exposed, including after incomplete input", arguments: [
        ("<p>Don't skip <b>this</b></p>", ["p", "b", "b", "p"]),
        ("<textarea><b>Hi</b></textarea-extra><i/></TEXTAREA><hr>", ["textarea", "TEXTAREA", "hr"]),
        ("<title>Show <b> and </b></title>", ["title", "title"]),
        ("<script type='text/template'><b>Hi</b></script><p>", ["script", "script", "p"]),
        ("<style>/* <ignored> */</style><br>", ["style", "style", "br"]),
        ("<script>if (x<y) {", ["script"]),
        ("<script src='file.js'/><ok/>", ["script", "ok"]),
        ("<style/>> <p>text</p>", ["style", "p", "p"]),
        ("<?xml version='1.0'?><title><nested/></title>", ["title", "nested", "title"]),
        ("<?process <hidden/> ?><root/>", ["root"]),
        ("<unfinished attr= <next/>", ["unfinished", "next"]),
        ("<a href='missing>\r\n<next>ok</next>", ["a", "next", "next"]),
        ("<!--><first/><!---><second/><!--text--!><third/>", ["first", "second", "third"]),
        ("<root><![CDATA[ unfinished <fake/>", ["root"]),
        ("<!-- unfinished <fake/>", [String]())
    ])
    func tagBoundaries(_ source: String, expected: [String]) throws {
        let code = try HighlightingCase(source, [:]).highlighted(.markup)
        let names = code.tokens.filter { $0.kind == .tag }.map { String(source[$0.range]) }
        #expect(names == expected)
    }
}
