//
//  SwiftHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Swift highlighting in context")
struct SwiftHighlightingRegressionTests {
    @Test("Contextual words can name bindings and their uses", arguments: [
        "set", "actor", "copy", "left", "right", "read", "prefix", "async"
    ])
    func contextualNames(name: String) throws {
        let code = "let \(name) = 1\nprint(\(name))"
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [.identifier, .identifier])
    }

    @Test("An assignment ending with a contextual name cannot change the next statement")
    func endOfStatement() throws {
        let code = """
        self.actor = actor
        if self.actor == "Sean Bean" { print(actor) }
        let name = actor
        print(name)
        """
        let result = try highlight(code)
        #expect(kinds(of: "actor", in: result) == [.property, .identifier, .property, .identifier, .identifier])
        #expect(kinds(of: "print", in: result) == [.function, .function])
    }

    @Test("The same contextual word can serve several roles within one fragment")
    func mixedRoles() throws {
        let result = try highlight("""
        actor Cache {
            var values: Set<Int> {
                get { storage }
                set { storage = newValue }
            }
            func set(_ set: Set<Int>) async { values = set }
        }
        let actor = Cache()
        let copy = copy values
        """)
        #expect(kinds(of: "actor", in: result) == [.keyword, .identifier])
        #expect(kinds(of: "set", in: result) == [.keyword, .function, .identifier, .identifier])
        #expect(kinds(of: "get", in: result) == [.keyword])
        #expect(kinds(of: "async", in: result) == [.keyword])
        #expect(kinds(of: "copy", in: result) == [.identifier, .keyword])
    }

    @Test("Contextual modifiers and literal keys retain their keyword styling", arguments: [
        ("for await value in stream { print(value) }", "await"),
        ("protocol Fetchable { func load() async }", "async"),
        ("let pair = await (request(), request())", "await"),
        ("class C { private(set) var x = 5 }", "set"),
        ("let labels = [true: \"yes\", false: \"no\"]", "true"),
        ("let labels = [true: \"yes\", false: \"no\"]", "false"),
        ("precedencegroup InOrder { associativity: left }", "left")
    ])
    func keywordRoles(code: String, name: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [.keyword])
    }

    @Test("Contextual words follow the surrounding declaration or expression", arguments: [
        ("let x = await\n    request()", "await", SyntaxTokenKind.keyword),
        ("let async = 2\nlet y = async - 1", "async", .identifier),
        ("func read(_ block: () -> Void) { block() }\nread { print(1) }", "read", .function),
        ("let output: Void = actor { print(1) }", "actor", .function),
        ("struct actor { var value: Int = 1 }", "actor", .className)
    ])
    func contextualExpressions(code: String, name: String, expected: SyntaxTokenKind) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result).last == expected)
    }

    @Test("A name that looks like an accessor can be called or subscripted", arguments: [
        ("func action() { set(get()) }", "set", SyntaxTokenKind.function),
        ("func readValue() -> Int { get() }", "get", .function),
        ("let set = [1, 2]\nprint(set[0])", "set", .identifier),
        ("let actor = 1\nlet x = 8 + actor\nprint(x)", "actor", .identifier)
    ])
    func callsAndReferences(code: String, name: String, expected: SyntaxTokenKind) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result).last == expected)
    }

    @Test("A following statement cannot turn a binding into a call or inherit a loop condition", arguments: [
        ("let value = number\n(a, b) = (b, a)", "number", SyntaxTokenKind.identifier),
        ("repeat { flag = false } while flag\nlet names = [1].map { String($0) }", "map", .function)
    ])
    func separateStatements(code: String, name: String, expected: SyntaxTokenKind) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [expected])
    }

    @Test("Accessors, argument labels and multiline conditions still work")
    func neighboringContexts() throws {
        let result = try highlight("""
        var value: Int {
            get { storage }
            set(updated) { storage = updated }
        }
        if enabled &&
            ready
        {
            show(in: window)
        }
        """)
        #expect(kinds(of: "set", in: result) == [.keyword])
        #expect(kinds(of: "get", in: result) == [.keyword])
        #expect(kinds(of: "ready", in: result) == [.identifier])
        #expect(kinds(of: "in", in: result) == [.identifier])
    }

    @Test("Labels and member names can look like keywords", arguments: [
        ("func username(for id: Int) -> String { \"Taylor\" }", "for", SyntaxTokenKind.identifier),
        ("let flavor = choices[person, default: \"Vanilla\"]", "default", .identifier),
        ("load(using: cache)", "using", .identifier),
        ("print(person.actor)", "actor", .property),
        ("settings.set(true, forKey: key)", "set", .function),
        ("func read() { }", "read", .function)
    ])
    func contextualMembers(code: String, name: String, expected: SyntaxTokenKind) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [expected])
    }

    @Test("An opening control-flow brace does not turn a value into a call", arguments: [
        ("if isLoggedIn { showHome() }", "isLoggedIn"),
        ("if firstCard == secondCard { win() }", "secondCard"),
        ("if let unwrapped = name { print(unwrapped) }", "name"),
        ("while running { tick() }", "running"),
        ("switch weather { default: break }", "weather"),
        ("for album in albums { print(album) }", "albums"),
        ("for item in items where available { buy(item) }", "available")
    ])
    func controlFlow(code: String, name: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [.identifier])
    }

    @Test("A member with a trailing closure is a call", arguments: [
        ("let names = users.map { $0.name }", "map"),
        ("views.filter { $0.isVisible }.forEach { show($0) }", "forEach"),
        ("Text(\"Learn\").onAppear { refresh() }", "onAppear"),
        ("let result = users.map /* names */ { $0.name }", "map")
    ])
    func trailingClosure(code: String, name: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [.function])
    }

    @Test("A closure in a condition can precede the statement body", arguments: [
        (#"if names.contains { $0 == "Bob" } { print(names) }"#, "contains"),
        (#"for name in names.filter { $0 != "" } { print(name) }"#, "filter")
    ])
    func conditionalCalls(code: String, name: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [.function])
    }

    @Test("Calling a function through an optional or forced unwrap", arguments: [
        "handler?()", "handler!()", "delegate.handler?(payload)"
    ])
    func optionalCalls(code: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: "handler", in: result) == [.function])
    }

    @Test("Generic functions are styled like other functions", arguments: [
        "func double<T: Numeric>(_ n: T) -> T { n + n }",
        "func double<T>(_ pair: (T, T)) -> [T] { [pair.0, pair.1] }",
        "func double /* generic */ <T: Numeric>(_ n: T) -> T { n + n }"
    ])
    func genericDeclaration(code: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: "double", in: result) == [.function])
    }

    @Test("Type names in declarations are distinct from labels and trailing calls", arguments: [
        ("let values: [String: Int] = [:]", "String", SyntaxTokenKind.className),
        ("func read<T>(_ type: T.Type) -> T { fatalError() }", "Type", .keyword),
        ("func start(_ text: String) -> String.Index { text.startIndex }", "Index", .className)
    ])
    func typePositions(code: String, name: String, expected: SyntaxTokenKind) throws {
        let result = try highlight(code)
        #expect(kinds(of: name, in: result) == [expected])
    }

    @Test("Delimiters isolate nested calls from enclosing conditions")
    func nestedCalls() throws {
        let result = try highlight("""
        if check(users.map { $0.name }) && user.isReady { refresh() }
        while active /* keep going */ { travel { tick() } }
        let isLess = lower < upper
        """)
        #expect(kinds(of: "map", in: result) == [.function])
        #expect(kinds(of: "isReady", in: result) == [.property])
        #expect(kinds(of: "active", in: result) == [.identifier])
        #expect(kinds(of: "travel", in: result) == [.function])
        #expect(kinds(of: "lower", in: result) == [.identifier])
    }

    @Test("Incorrect lesson examples still distinguish reserved words from names", arguments: [
        ("func init(title: String) { }", "init"),
        ("func deinit() { }", "deinit"),
        ("struct Dog (var name: String)", "var")
    ])
    func malformedDeclarations(code: String, word: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: word, in: result) == [.keyword])
    }

    @Test("Division following a postfix unwrap stays arithmetic", arguments: [
        "let result = number! / 2 / 3",
        "let result = optionalCount! / divisor / 2",
        #"let text = "Answer: \(number! / 2 / 3)""#
    ])
    func divisionAfterUnwrap(code: String) throws {
        let result = try highlight(code)
        #expect(kinds(of: "/", in: result) == [.operator, .operator])
        #expect(result.tokens.allSatisfy { $0.kind != .regex })
    }

    @Test("A line comment before a bare regex leaves the expression intact")
    func regexAfterComment() throws {
        let result = try highlight("let pattern = // omitted\n    /ab+c/")
        #expect(kinds(of: "// omitted", in: result) == [.comment])
        #expect(kinds(of: "/ab+c/", in: result) == [.regex])
    }

    @Test("An unfinished single-line string leaves the next line available to highlight", arguments: [
        "\"missing quote\n", "\"missing quote\r\n", "#\"unfinished raw\n",
        "\"trailing slash\\\n", "\"hello \\(name)\n"
    ])
    func unfinishedString(prefix: String) throws {
        let result = try highlight("let text = " + prefix + "let answer = 42 // next line")
        #expect(kinds(of: "answer", in: result) == [.identifier])
        #expect(kinds(of: "42", in: result) == [.number])
        #expect(kinds(of: "// next line", in: result) == [.comment])
    }

    @Test("A single-line string inside interpolation also recovers at a line break")
    func nestedRecovery() throws {
        let code = "let text = \"\\(format(\"unfinished\n))\"\nlet next = 42"
        let result = try highlight(code)
        #expect(kinds(of: "next", in: result) == [.identifier])
        #expect(kinds(of: "42", in: result) == [.number])
        #expect(result.tokens.last?.scopes.contains("interpolation") == false)
    }

    private func highlight(_ source: String) throws -> HighlightedCode {
        let result = try SyntaxHighlighter().highlight(source, language: .swift)
        #expect(result.source == source)
        result.validateRanges()
        return result
    }

    private func kinds(of word: String, in result: HighlightedCode) -> [SyntaxTokenKind] {
        result.tokens.filter { result.source[$0.range] == word }.map(\.kind)
    }
}
