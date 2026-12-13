//
//  RustHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

struct RustHighlightingRegressionTests {
    @Test("Rust distinguishes characters, byte escapes, lifetimes and loop labels", arguments: [
        HighlightingCase("fn pick<'a>(x: &'a str) -> &'a str { x }", ["pick": .function, "'a": .variable, "str": .builtin]),
        HighlightingCase("let x: &'static str = get(); let y: Ref<'_>;", ["'static": .variable, "'_": .variable, "get": .function]),
        HighlightingCase("for<'α> fn(&'α str, char) -> bool", ["'α": .variable, "char": .builtin, "bool": .builtin]),
        HighlightingCase("'outer: loop { break 'outer; }", ["'outer": .variable, ":": .operator, "break": .keyword]),
        HighlightingCase("fn f<'r#match>(x: &'r#match X) { let r = 'r'; }", ["'r#match": .variable, "'r'": .string]),
        HighlightingCase("['a', 'λ', '/', '\"', b'X']; done()", ["'a'": .string, "'λ'": .string, "'/'": .string, "'\"'": .string, "b'X'": .string, "done": .function]),
        HighlightingCase(#"['\'', '\\', '\n', '\u{1F_680}']"#, [#"'\''"#: .string, #"'\\'"#: .string, #"'\n'"#: .string, #"'\u{1F_680}'"#: .string]),
        HighlightingCase(#"let bytes = [b'\xFF', b'\0', b'\''];"#, [#"b'\xFF'"#: .string, #"b'\0'"#: .string, #"b'\''"#: .string]),
        HighlightingCase("let part = b'\\x\r\nlet ok = true;", ["b'\\x": .string, "ok": .identifier, "true": .boolean])
    ])
    func apostrophes(_ sample: HighlightingCase) throws {
        try sample.check(.rust)
    }

    @Test("Rust string prefixes and raw identifiers keep their full ranges", arguments: [
        HighlightingCase("let s = \"one\r\n// two\"; done();", ["\"one\r\n// two\"": .string, "done": .function]),
        HighlightingCase("let bytes = b\"one\n/* two */\";", ["b\"one\n/* two */\"": .string]),
        HighlightingCase(#"c"say \"hi\"".as_ptr()"#, [#"c"say \"hi\"""#: .string, "as_ptr": .function]),
        HighlightingCase("cr##\"a\"#\n// b\"##; next()", ["cr##\"a\"#\n// b\"##": .string, "next": .function]),
        HighlightingCase("br#\"a\\\"#; r##\"b\"##; r#type", ["br#\"a\\\"#": .string, "r##\"b\"##": .string, "r#type": .identifier]),
        HighlightingCase("let r#gen = item.r#type; r#match(r#gen)", ["r#gen": .identifier, "r#type": .property, "r#match": .function]),
        HighlightingCase("struct r#struct; fn r#move<T>() {}", ["r#struct": .className, "r#move": .function]),
        HighlightingCase("type Handler = fn(r#type); fn /* doc */ r#try<T>() {}", ["Handler": .className, "r#type": .identifier, "r#try": .function]),
        HighlightingCase("let r#café = cr#\"not closed\n// still raw", ["r#café": .identifier, "cr#\"not closed\n// still raw": .string])
    ])
    func stringsAndRawNames(_ sample: HighlightingCase) throws {
        try sample.check(.rust)
    }

    @Test("Rust macros, patterns and attributes retain nested tokens", arguments: [
        HighlightingCase(#"std::println!("{}", vec![1, 2]);"#, ["println!": .function, "vec!": .function, #""{}""#: .string]),
        HighlightingCase("wrap! { r#try!(x) }", ["wrap!": .function, "r#try!": .function]),
        HighlightingCase("if!(test) { report ! (test); }", ["if": .keyword, "!": .operator, "report": .function]),
        HighlightingCase("macro_rules! emit { ($x:expr) => { $crate::log!($x) }; }", ["macro_rules!": .keyword, "emit": .function, "$x": .variable, "$crate": .variable, "log!": .function]),
        HighlightingCase("if left!=right && !ready { return false; }", ["left": .identifier, "!=": .operator, "!": .operator, "false": .boolean]),
        HighlightingCase("match x { n@Some(_) => n, None => None }", ["@": .operator, "Some": .builtin, "None": .builtin, "=>": .operator]),
        HighlightingCase("#[derive(Debug, Clone)] struct Pair<T>(T, T);", ["derive": .attribute, "Debug": .className, "Clone": .builtin, "Pair": .className]),
        HighlightingCase("#![allow(dead_code)]\r\n#[tokio::main] async fn main() {}", ["allow": .attribute, "tokio::main": .attribute, "async": .keyword, "main": .function]),
        HighlightingCase("#[cfg(feature = \"fast\")] fn run() {}", ["cfg": .attribute, "feature": .identifier, "\"fast\"": .string, "run": .function])
    ])
    func macrosAndAttributes(_ sample: HighlightingCase) throws {
        try sample.check(.rust)
    }

    @Test("Rust punctuation respects ranges, suffixes, tuple fields and method calls", arguments: [
        HighlightingCase("for i in 0..=12u8 { f(i); }", ["0": .number, "..=": .operator, "12u8": .number]),
        HighlightingCase("[2., 12e3_f64, 0xff_u8, 12foo]", ["2.": .number, "12e3_f64": .number, "0xff_u8": .number, "12": .number, "foo": .identifier]),
        HighlightingCase("for n in 0..255u8 { work(n); }", ["..": .operator, "255u8": .number]),
        HighlightingCase("let range = 0.0..2.5f32;", ["0.0": .number, "..": .operator, "2.5f32": .number]),
        HighlightingCase("tuple.0.1", [".": .operator, "0": .number, "1": .number]),
        HighlightingCase("0x1.abs() + 1.f()", ["0x1": .number, "abs": .function, "1": .number, "f": .function]),
        HighlightingCase("open()?.rows().collect::<Vec<_>>()", ["?": .operator, ".": .operator, "rows": .function, "collect": .function, "Vec": .builtin]),
        HighlightingCase("let y = **ptr; let x = a--b;", ["*": .operator, "-": .operator]),
        HighlightingCase("union Bits { i: u32 } let merged = a.union(&b);", ["union": .keyword, "Bits": .className, "u32": .builtin]),
        HighlightingCase("let raw_ptr = &raw const data; unsafe extern \"C\" { safe fn read(); }", ["raw": .keyword, "const": .keyword, "safe": .keyword, "read": .function]),
        HighlightingCase("let raw = safe(); reader.try_into().await?", ["raw": .identifier, "safe": .function, "try_into": .function, "await": .keyword]),
        HighlightingCase("let u = a.union(&b); let value = Box::new(Ok(true));", ["union": .function, "Box": .builtin, "Ok": .builtin, "true": .boolean])
    ])
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.rust)
    }

    @Test("Rust documentation markers exclude separators and empty block comments", arguments: [
        HighlightingCase("#!/usr/bin/env rust-script\n#![no_std]", ["#!/usr/bin/env rust-script": .comment, "no_std": .attribute]),
        HighlightingCase("//// rule\r\n/// docs\r\n//! module", ["//// rule": .comment, "/// docs": .documentationComment, "//! module": .documentationComment]),
        HighlightingCase("/**/ /*** rule /* nested */ */ /** docs */ /*! module */", ["/**/": .comment, "/*** rule /* nested */ */": .comment, "/** docs */": .documentationComment, "/*! module */": .documentationComment])
    ])
    func documentation(_ sample: HighlightingCase) throws {
        try sample.check(.rust)
    }
}
