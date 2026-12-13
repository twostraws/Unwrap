//
//  ScalaHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Scala highlighting")
struct ScalaHighlightingRegressionTests {
    @Test("String interpolators include their prefix and resume after substitutions", arguments: [
        HighlightingCase(#"s"Hello, $name!""#, ["s\"Hello, ": .string, "$": .operator, "name": .identifier, "!\"": .string]),
        HighlightingCase(#"f"$price%1.2f""#, ["f\"": .string, "$": .operator, "price": .identifier, "%1.2f\"": .string]),
        HighlightingCase(#"raw"\d+\s+$word""#, ["raw\"\\d+\\s+": .string, "$": .operator, "word": .identifier, "\"": .string]),
        HighlightingCase(#"sql"SELECT * FROM users WHERE id = ${user.id}""#, [
            "sql\"SELECT * FROM users WHERE id = ": .string, "${": .operator, "user": .identifier, "id": .property, "}": .operator, "\"": .string
        ]),
        HighlightingCase(#"s"${names.mkString(", ")}!""#, [
            "s\"": .string, "${": .operator, "mkString": .function, "\", \"": .string, "}": .operator, "!\"": .string
        ]),
        HighlightingCase(#"s"${items.map { x => s"$x: ${x.getOrElse("none")}" }}""#, [
            "s\"": .string, "map": .function, "=>": .operator, "$": .operator, ": ": .string, "getOrElse": .function, "\"none\"": .string
        ]),
        HighlightingCase(#"s"${if (c == '}') "}" else "{"}""#, [
            "if": .keyword, "'}'": .string, "\"}\"": .string, "else": .keyword, "\"{\"": .string, "}": .operator
        ]),
        HighlightingCase(#"s"${read(/* } /* nested */ " */ "λ")}""#, [
            "read": .function, "/* } /* nested */ \" */": .comment, "\"λ\"": .string, "}": .operator
        ]),
        HighlightingCase("s\"${read(// }\r\n  \"café\")}\"", [
            "read": .function, "// }": .comment, "\"café\"": .string, "}": .operator
        ]),
        HighlightingCase(#"s"${`a}b`.getOrElse("n/a")}""#, [
            "`a}b`": .identifier, "getOrElse": .function, "\"n/a\"": .string, "}": .operator
        ]),
        HighlightingCase(#"s"$${escaped} $"quoted$"""#, [#"s"$${escaped} $"quoted$"""#: .string]),
        HighlightingCase("s\"\"\"\r\n${read(\"\"\"inner\"\"\")}\r\n\"\"\"", [
            "s\"\"\"\r\n": .string, "read": .function, "\"\"\"inner\"\"\"": .string, "\r\n\"\"\"": .string
        ]),
        HighlightingCase(#""""a "quote"""""#, [#""""a "quote"""""#: .string])
    ])
    func strings(_ sample: HighlightingCase) throws {
        var expected = sample.expectations
        expected["stripMargin"] = .property
        expected["done"] = .identifier
        expected["true"] = .boolean
        try HighlightingCase("val text = \(sample.source).stripMargin; val done = true", expected).check(.scala)
    }

    @Test("Apostrophes distinguish characters, Scala 2 symbols and Scala 3 quotations", arguments: [
        HighlightingCase(#"val ch = '\''; val tab = '\t'; val greek = 'λ'"#, [
            #"'\''"#: .string, #"'\t'"#: .string, "'λ'": .string
        ]),
        HighlightingCase("val values = Map('on -> true, 'off -> false)", [
            "'on": .string, "->": .operator, "true": .boolean, "'off": .string, "false": .boolean
        ]),
        HighlightingCase("val expr = '{ val x = 1; x + 2 }; val t = '[List[Int]]", [
            "'": .operator, "x": .identifier, "1": .number, "+": .operator, "List": .className, "Int": .builtin
        ]),
        HighlightingCase("inline def twice(x: Int) = ${ twiceImpl('x) }; val ok = true", [
            "$": .operator, "twiceImpl": .function, "'x": .string, "ok": .identifier, "true": .boolean
        ])
    ])
    func apostrophes(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }

    @Test("Operators and symbolic names are indivisible and respect comments", arguments: [
        HighlightingCase("for x <- xs if x >= 0 yield x +: tail ::: Nil", [
            "<-": .operator, ">=": .operator, "+:": .operator, ":::": .operator, "Nil": .className
        ]),
        HighlightingCase("type F = [X >: Bottom <: Top] =>> Env ?=> X", [
            ">:": .operator, "<:": .operator, "=>>": .operator, "?=>": .operator
        ]),
        HighlightingCase("def <+>(rhs: Vec): Vec = lhs ⊕ rhs", [
            "<+>": .function, "rhs": .identifier, "⊕": .operator
        ]),
        HighlightingCase("def size_=(n: Int): Unit = data = n; def unary_! = false", [
            "size_=": .function, "unary_!": .function, "n": .identifier, "Unit": .builtin
        ]),
        HighlightingCase("val x = a ++/* nested /* ok */ */b // done", [
            "++": .operator, "/* nested /* ok */ */": .comment, "b": .identifier, "// done": .comment
        ]),
        HighlightingCase("case item @ Some(_) => item", [
            "@": .operator, "_": .keyword, "=>": .operator, "item": .identifier
        ]),
        HighlightingCase("val inc = items.map(_+1); println(inc: _*)", [
            "_": .keyword, "+": .operator, "*": .operator, "1": .number
        ]),
        HighlightingCase("type T = Outer#Inner; val both = xs |+| ys", [
            "#": .operator, "Inner": .className, "|+|": .operator
        ])
    ])
    func operators(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }

    @Test("Quoted names, calls and annotations", arguments: [
        HighlightingCase("val `type` = instance.`match`", ["`type`": .identifier, "`match`": .property]),
        HighlightingCase("def `add one`(x: Int) = x + 1; obj.`return`(x)", [
            "`add one`": .function, "`return`": .function
        ]),
        HighlightingCase("class `enum`(val café: String); val $cache$1 = café", [
            "`enum`": .className, "café": .identifier, "$cache$1": .identifier
        ]),
        HighlightingCase("@scala.annotation.tailrec def loop(n: Int): Int = loop(n - 1)", [
            "@scala.annotation.tailrec": .attribute, "loop": .function, "n": .identifier
        ]),
        HighlightingCase("val names = xs.collect { case x: String => x }.map[Int](_.length)", [
            "collect": .function, "map": .function, "Int": .builtin, "length": .property
        ]),
        HighlightingCase("class Child(n: Int) extends Parent(n); val obj = new Box(42)", [
            "Child": .className, "Parent": .className, "Box": .className, "42": .number
        ]),
        HighlightingCase("items.flatMap:\n  x => x.children.map: y => y.value: Int", [
            "flatMap": .function, "map": .function, "children": .property, "value": .property, "Int": .builtin
        ]),
        HighlightingCase("val ev = summon[Ordering[List[Int]]]; val ok = value.isInstanceOf[String]", [
            "summon": .function, "Ordering": .className, "List": .className, "isInstanceOf": .function
        ])
    ])
    func names(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }

    @Test("Contextual keywords in declarations and ordinary expressions", arguments: [
        HighlightingCase("extension [A](xs: List[A])\n  infix def append(ys: List[A]) = xs ++ ys", [
            "extension": .keyword, "infix": .keyword, "append": .function, "++": .operator
        ]),
        HighlightingCase("open class Box derives CanEqual\nend Box", [
            "open": .keyword, "Box": .className, "derives": .keyword, "end": .keyword
        ]),
        HighlightingCase("opaque type Id = Long; transparent inline def id(using c: Context) = c.id", [
            "opaque": .keyword, "Id": .className, "transparent": .keyword, "inline": .keyword, "using": .keyword
        ]),
        HighlightingCase("import scala.util.{Try as Attempt, Success}", [
            "as": .keyword, "Try": .className, "Attempt": .className
        ]),
        HighlightingCase("val end = reader.open(path).end; val using = config.using", [
            "end": .identifier, "open": .function, "using": .identifier
        ]),
        HighlightingCase("val stop = end\r\nprintln(stop)", ["end": .identifier, "println": .function]),
        HighlightingCase("def inline(n: Int) = n; val as = 1; val extension = file.extension", [
            "inline": .function, "as": .identifier, "extension": .property
        ])
    ])
    func keywords(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }

    @Test("Literal boundaries and incomplete editor input", arguments: [
        HighlightingCase(#"input match { case"ready" => true }"#, [
            "case": .keyword, #""ready""#: .string, "=>": .operator, "true": .boolean
        ]),
        HighlightingCase("val n = 1.toLong + 0xFF_FFL + 1_000L + .5e-3F + 2.0D", [
            "1": .number, "toLong": .property, "0xFF_FFL": .number, "1_000L": .number, ".5e-3F": .number, "2.0D": .number
        ]),
        HighlightingCase("val `unfinished\r\nval done = 42", ["`unfinished": .identifier, "done": .identifier, "42": .number]),
        HighlightingCase("val msg = s\"oops\\\r\nval done = 42", ["s\"oops\\": .string, "done": .identifier, "42": .number]),
        HighlightingCase("val msg = s\"${name.trim", [
            "s\"": .string, "${": .operator, "name": .identifier, "trim": .property
        ]),
        HighlightingCase("val msg = s\"${name\r\nval done = 42", [
            "s\"": .string, "${": .operator, "name": .identifier, "done": .identifier, "42": .number
        ]),
        HighlightingCase("val msg = \"\"\"one\r\ntwo", ["\"\"\"one\r\ntwo": .string]),
        HighlightingCase("#!/usr/bin/env scala\r\n@main def run() = println(42)", [
            "#!/usr/bin/env scala": .comment, "@main": .attribute, "run": .function, "println": .function
        ])
    ])
    func boundaries(_ sample: HighlightingCase) throws {
        try sample.check(.scala)
    }
}
