//
//  GoHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Go highlighting")
struct GoHighlightingRegressionTests {
    @Test("Multiplication and dereferencing preserve field selectors", arguments: [
        "area := r.Width * r.Height", "area := width*r.Height", "return 2 * r.Height",
        "return size() * r.Height", "return widths[i] * r.Height", "return (r.Width + 1) * r.Height",
        "return r.Width * /* scale */ r.Height", "return r.Width *\n r.Height",
        "n := *r.Height", "n := width * *r.Height", "f(width * r.Height)",
        "s := make([]int, r.Width * r.Height)", "return r.Width * r.Height * scale",
        "var ( area = r.Width * r.Height )", "f()(r.Width * r.Height)"
    ])
    func fieldAfterStar(_ source: String) throws {
        try HighlightingCase(source, ["Height": .property]).check(.go)
    }

    @Test("Pointers to package types remain types", arguments: [
        "var p *geometry.Point", "var p **geometry.Point", "type P *geometry.Point",
        "type P = *geometry.Point", "func f(p *geometry.Point) {}", "func f() *geometry.Point {}",
        "func f() (int, *geometry.Point) {}", "type S struct { P *geometry.Point }",
        "items := []*geometry.Point{}", "var m map[string]*geometry.Point",
        "p := new(*geometry.Point)", "p := value.(*geometry.Point)", "lookup[*geometry.Point]()",
        "func f[T any](p *geometry.Point) {}", "func (r R) f(p *geometry.Point) {}",
        "var a, b *geometry.Point", "var values [2]*geometry.Point", "p := (*geometry.Point)(nil)",
        "type Repository interface { Load(p *geometry.Point) }", "var p [2][3]*geometry.Point",
        "type Box[T *geometry.Point,] struct{}", "var p Box[*geometry.Point]",
        "var ( p *geometry.Point )", "fn := (*geometry.Point).Scale"
    ])
    func qualifiedPointer(_ source: String) throws {
        try HighlightingCase(source, ["Point": .className]).check(.go)
    }

    @Test("Go operators and predeclared names", arguments: [
        HighlightingCase("func emit(out chan<- int, in <-chan int) { n, ok := <-in; out <- n }", [
            "emit": .function, "chan": .keyword, "<-": .operator, ":=": .operator, "ok": .identifier
        ]),
        HighlightingCase("select { case v := <-updates: go handle(v); default: return }", [
            "select": .keyword, "case": .keyword, ":=": .operator, "<-": .operator, "go": .keyword, "handle": .function
        ]),
        HighlightingCase("func drop(flags, mask uint) uint { flags &^= mask; return flags &^ 1 }", [
            "uint": .builtin, "&^=": .operator, "&^": .operator
        ]),
        HighlightingCase("const ( Read = 1 << iota; Write )", [
            "Read": .identifier, "<<": .operator, "iota": .builtin, "Write": .identifier
        ]),
        HighlightingCase("if err != nil { defer close(done); panic(err) }", [
            "nil": .builtin, "!=": .operator, "defer": .keyword, "close": .builtin, "panic": .builtin
        ]),
        HighlightingCase("func collect(xs ...int) []int { clear(xs); return append(xs, min(1, max(xs...))) }", [
            "...": .operator, "int": .builtin, "clear": .builtin, "append": .builtin, "min": .builtin, "max": .builtin
        ])
    ])
    func operatorsAndBuiltins(_ sample: HighlightingCase) throws {
        try sample.check(.go)
    }

    @Test("Adjacent unary operators stay separate from channel arrows and assignments")
    func adjacentOperators() throws {
        let sample = HighlightingCase("value:=**ptr; out<--value; bits&^=1; count++", [:])
        let highlighted = try sample.highlighted(.go)
        let operators = highlighted.tokens.filter { $0.kind == .operator }.map { String(sample.source[$0.range]) }
        #expect(operators == [":=", "*", "*", "<-", "-", "&^=", "++"])
    }

    @Test("Receivers, fields, methods and declarations", arguments: [
        HighlightingCase("func (s *Store[K, V]) Lookup(key K) (V, bool) { return s.Values[key], true }", [
            "s": .identifier, "Store": .className, "Lookup": .function, "Values": .property, "bool": .builtin, "true": .boolean
        ]),
        HighlightingCase("func (c counter) inc() { c.value++ }", [
            "c": .identifier, "counter": .className, "inc": .function, "value": .property, "++": .operator
        ]),
        HighlightingCase("func (item *node) len /* units */ () int { return len(item.data) }", [
            "node": .className, "len": .function, "/* units */": .comment, "data": .property
        ]),
        HighlightingCase("func max(a, b int) int { return a + b }", ["max": .function, "int": .builtin]),
        HighlightingCase("go func(value int) { fmt.Println(value) }(42)", [
            "value": .identifier, "fmt": .identifier, "Println": .function, "42": .number
        ]),
        HighlightingCase(#"type User struct { Name string `json:"name"`; id, age int; io.Reader }"#, [
            "User": .className, "Name": .property, "id": .property, "age": .property, "Reader": .className
        ]),
        HighlightingCase("type (\r\n entry struct { value []byte }\r\n index = map[string]entry\r\n)", [
            "entry": .className, "index": .className, "value": .property, "byte": .builtin, "map": .keyword
        ]),
        HighlightingCase("u := domain.User{Name: src.Name, active: false}", [
            "User": .className, "Name": .property, "active": .property, "false": .boolean
        ]),
        HighlightingCase("func serve(ctx context.Context, w http.ResponseWriter) { w.Header().Set(\"id\", ctx.UserID) }", [
            "Context": .className, "ResponseWriter": .className, "Header": .function, "Set": .function, "UserID": .property
        ]),
        HighlightingCase("obj.len = obj.cap; obj.clear(); result := obj.true", [
            "len": .property, "cap": .property, "clear": .function, "true": .property
        ]),
        HighlightingCase("type reader interface { Read(p []byte) (n int, err error) }", [
            "reader": .className, "interface": .keyword, "Read": .function, "p": .identifier, "error": .builtin
        ]),
        HighlightingCase("type record struct {\n Base[int]\n Active bool\n Payload [32]byte\n}", [
            "Base": .className, "Active": .property, "Payload": .property
        ]),
        HighlightingCase("type alias = time.Time; var _ io.Writer = (*logBuffer)(nil)", [
            "alias": .className, "Time": .className, "Writer": .className, "nil": .builtin
        ]),
        HighlightingCase("if job.Ready { job.Start() }; switch job.State { case idle: return }", [
            "Ready": .property, "State": .property, "Start": .function, "idle": .identifier
        ]),
        HighlightingCase("x := struct{ a int; B string }{a: 1, B: \"text\"}; y, ok := obj.(io.Reader)", [
            "a": .property, "B": .property, "Reader": .className
        ]),
        HighlightingCase("func pipe() (io.Reader, io.Writer) { return io.Pipe() }", [
            "Reader": .className, "Writer": .className, "Pipe": .function
        ]),
        HighlightingCase("p := model.Pair[int, string]{Key: ids[req.UserID], Value: req.Text}", [
            "Pair": .className, "Key": .property, "UserID": .property, "Value": .property, "Text": .property
        ]),
        HighlightingCase("users := []User{{Name: \"Sue\"}, {Name: \"Lee\"}}", [
            "User": .className, "Name": .property
        ]),
        HighlightingCase("func f() { values := m[start:end]; switch state { case ready: return } }", [
            "start": .identifier, "end": .identifier, "state": .identifier, "ready": .identifier
        ])
    ])
    func names(_ sample: HighlightingCase) throws {
        try sample.check(.go)
    }

    @Test("Generic calls, constraints and indexed values", arguments: [
        HighlightingCase("func sum[T ~int | ~float64](xs []T) T { return sum[T](xs) }", [
            "sum": .function, "T": .className, "~": .operator, "|": .operator, "float64": .builtin
        ]),
        HighlightingCase("cloned := slices.Clone[[]*pkg.Item](items)", [
            "Clone": .function, "Item": .className, "items": .identifier
        ]),
        HighlightingCase("client := New[http.Client](); handlers[i](request)", [
            "New": .function, "Client": .className, "handlers": .identifier, "i": .identifier
        ]),
        HighlightingCase("result := transform[map[string][]int, any](values)", [
            "transform": .function, "map": .keyword, "string": .builtin, "any": .builtin
        ]),
        HighlightingCase("x := first /* type */ [ /* ] */ []string ] /* call */ (names)", [
            "first": .function, "/* ] */": .comment, "/* call */": .comment, "names": .identifier
        ]),
        HighlightingCase("type pair[A, B any] struct { Left A; Right B }; p := pair[int, string]{Left: 3}", [
            "pair": .className, "Left": .property, "Right": .property, "any": .builtin
        ]),
        HighlightingCase("x := handlers[0](req); value := data[i:j]; m := map[string]int{key: 1}", [
            "handlers": .identifier, "data": .identifier, "i": .identifier, "key": .identifier
        ]),
        HighlightingCase("value := lookup[map[string][]", [
            "lookup": .identifier, "map": .keyword, "string": .builtin
        ])
    ])
    func generics(_ sample: HighlightingCase) throws {
        try sample.check(.go)
    }

    @Test("Declarations and references retain their roles in the same fragment")
    func repeatedNames() throws {
        let sample = HighlightingCase("""
        type pair[T any] struct { Value T }
        func (p pair[T]) clone() pair[T] { return pair[T]{Value: p.Value} }
        func first[T any](items []T) T { return items[0] }
        var result = first[int](xs)
        """, [:])
        let code = try sample.highlighted(.go)
        func kinds(_ name: String) -> [SyntaxTokenKind] {
            code.tokens.filter { sample.source[$0.range] == name }.map(\.kind)
        }
        #expect(kinds("pair") == [.className, .className, .className, .className])
        #expect(kinds("p") == [.identifier, .identifier])
        #expect(kinds("Value") == [.property, .property, .property])
        #expect(kinds("first") == [.function, .function])
        #expect(code.tokens.allSatisfy { $0.scopes == ["source.go", $0.kind.rawValue] })
        #expect(!code.tokens.contains { $0.kind == .plain })
    }

    @Test("Block-local types stop affecting identifiers when the block closes")
    func localTypes() throws {
        let sample = HighlightingCase("""
        func a() { type temp struct{}; var value temp; use(value) }
        func b() { temp := 3; print(temp) }
        """, [:])
        let code = try sample.highlighted(.go)
        let names = code.tokens.filter { sample.source[$0.range] == "temp" }.map(\.kind)
        #expect(names == [.className, .className, .identifier, .identifier])
    }

    @Test("Go literals, directives and line boundaries", arguments: [
        HighlightingCase("const n = .5e-2i + 0x_1.fp+3i + 42.i", [
            ".5e-2i": .number, "0x_1.fp+3i": .number, "42.i": .number
        ]),
        HighlightingCase("bits := 0b_1100_0011 | 0o_755 | 0x_cafe; scale := 1_0.e+2", [
            "0b_1100_0011": .number, "0o_755": .number, "0x_cafe": .number, "1_0.e+2": .number
        ]),
        HighlightingCase(#"letters := []rune{'界', '\'', '\u03BB', '\x41', '\123'}"#, [
            "rune": .builtin, "'界'": .string, #"'\''"#: .string, #"'\u03BB'"#: .string, #"'\x41'"#: .string, #"'\123'"#: .string
        ]),
        HighlightingCase(#"fmt.Println("a \"quote\" // b", "c\\") // done"#, [
            #""a \"quote\" // b""#: .string, #""c\\""#: .string, "// done": .comment
        ]),
        HighlightingCase("名字 := `//go:build x\r\n/* still raw */\\`; done()", [
            "名字": .identifier, "`//go:build x\r\n/* still raw */\\`": .string, "done": .function
        ]),
        HighlightingCase("s := \"broken\\\r\nreturn false", ["\"broken\\": .string, "return": .keyword, "false": .boolean]),
        HighlightingCase("r := '\\\nnext := 1", ["'\\": .string, "next": .identifier, "1": .number]),
        HighlightingCase("//go:build linux && amd64\r\n\r\npackage demo", [
            "//go:build linux && amd64": .directive, "package": .keyword, "demo": .identifier
        ]),
        HighlightingCase("//go:embed assets/*\nvar files embed.FS\n// go:embed example", [
            "//go:embed assets/*": .directive, "files": .identifier, "FS": .className, "// go:embed example": .comment
        ]),
        HighlightingCase("//go:generate stringer -type=Color\n// generate\nfunc run() {}", [
            "//go:generate stringer -type=Color": .directive, "// generate": .comment, "run": .function
        ])
    ])
    func literalsAndDirectives(_ sample: HighlightingCase) throws {
        try sample.check(.go)
    }
}
