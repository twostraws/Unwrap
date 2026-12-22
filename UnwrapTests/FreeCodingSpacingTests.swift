//
//  FreeCodingSpacingTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Free Coding spacing and semicolons")
struct FreeCodingSpacingTests {
    typealias Answer = FreeCodingAnswerFixtures.LearnerAnswer
    typealias Question = FreeCodingAnswerFixtures.Question

    @Test("Spacing that Swift rejects cannot pass", arguments: [
        Answer(question: Question.countFives, summary: "Space after = but not before", code: "var total= 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Space before = but not after", code: "var total =0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Space after += but not before", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total+= 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Space before += but not after", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total +=1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Space before == but not after", code: "var total = 0\nfor number in numbers {\n    if number ==5 {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Space after == but not before", code: "var total = 0\nfor number in numbers {\n    if number== 5 {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Comparison in a closure", code: "print(numbers.filter { $0 ==5 }.count)"),
        Answer(question: Question.countFives, summary: "Question mark joined to the value it tests", code: "let total = numbers.reduce(0) { $0 + ($1 == 5? 1 : 0) }\nprint(total)"),
        Answer(question: Question.countFives, summary: "No space after in", code: "var total = 0\nfor number innumbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Call's parentheses on the next line", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint\n(total)"),
        Answer(question: Question.square, summary: "Space after * but not before", code: "func square(n: Int) -> Int {\n    return n* n\n}"),
        Answer(question: Question.square, summary: "Space before * but not after", code: "func square(n: Int) -> Int {\n    return n *n\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "No space after return", code: "func same(a: String, b: String) -> Bool {\n    if a.lowercased() == b.lowercased() {\n        returntrue\n    } else {\n        return false\n    }\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "No space before !=", code: "func same(a: String, b: String) -> Bool {\n    if a.lowercased()!= b.lowercased() {\n        return false\n    }\n    return true\n}"),
        Answer(question: Question.doubleNumbers, summary: "Multiplication in a closure", code: "let doubled = numbers.map { $0 *2 }"),
        Answer(question: Question.evenNumbers, summary: "Space before a range operator but not after", code: "var evens = [Int]()\nfor i in 1 ...100 {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "Space after a range operator but not before", code: "var evens = [Int]()\nfor i in 1... 100 {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "Space after an autocorrected ellipsis but not before", code: "var evens = [Int]()\nfor i in 1… 100 {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "No space between in and a range", code: "var evens = [Int]()\nfor i in1...100 {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "No space before where", code: "var evens = [Int]()\nfor i in 1...100where i % 2 == 0 {\n    evens.append(i)\n}"),
        Answer(question: Question.evenNumbers, summary: "Space before % but not after", code: "var evens = [Int]()\nfor i in 1...100 {\n    if i %2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.findTerrys, summary: "No space after guard", code: #"var terrys = [String]()\#nfor i in 0..<names.count {\#n    guard!names[i].hasPrefix("Terry") else {\#n        terrys.append(names[i])\#n        continue\#n    }\#n    continue\#n}"#),
        Answer(question: Question.findTerrys, summary: "Subscript on the next line", code: #"var terrys = [String]()\#nfor name in names {\#n    if name.split(separator: " ")\#n[0] == "Terry" {\#n        terrys.append(name)\#n    }\#n}"#),
        Answer(question: Question.playerScore, summary: "No space after struct", code: #"structPlayer {\#n    var score: Int {\#n        didSet {\#n            print("The score is now \(score)")\#n        }\#n    }\#n}"#),
        Answer(question: Question.doubleNumbers, summary: "End of a range on the next line", code: "var doubled = [Int]()\nfor i in 0...\n(numbers.count - 1) {\n    doubled.append(numbers[i] * 2)\n}"),
        Answer(question: Question.joinStrings, summary: "Line break before a closing quote", code: #"func join(a: String, b: String) -> String {\#n    return "\(a)\(b)\#n"\#n}"#),
        Answer(question: Question.sameIgnoringCase, summary: "No spaces around != after a call", code: "func same(a: String, b: String) -> Bool {\n    if a.lowercased()!=b.lowercased() {\n        return false\n    }\n    return true\n}"),
        Answer(question: Question.countFives, summary: "No spaces around != after a name", code: "var total = 0\nfor number in numbers {\n    if number!=5 { continue }\n    total += 1\n}\nprint(total)"),
        Answer(question: Question.product, summary: "Space after a decimal point in a sample call", code: "func product(a: Double, b: Double) -> Double {\n    return a * b\n}\nprint(product(a: 1. 5, b: 2))"),
        Answer(question: Question.doubleNumbers, summary: "Line break before a closure in parentheses", code: "let doubled = numbers.map\n({ $0 * 2 })")
    ])
    func invalidSpacing(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("A semicolon anywhere but the end of a statement cannot pass", arguments: [
        Answer(question: Question.countFives, summary: "Before a loop's body", code: "var total = 0\nfor number in numbers; {\n    if number == 5 {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Before a condition's body", code: "var total = 0\nfor number in numbers {\n    if number == 5; {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Straight after an opening brace", code: "var total = 0\nfor number in numbers {;\n    if number == 5 {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Two in a row", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1;;\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Between a function and its parentheses", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint;(total)"),
        Answer(question: Question.square, summary: "Before any code", code: ";func square(n: Int) -> Int {\n    return n * n\n}"),
        Answer(question: Question.square, summary: "Before a function's body", code: "func square(n: Int) -> Int; {\n    return n * n\n}"),
        Answer(question: Question.square, summary: "Before a return type", code: "func square(n: Int); -> Int {\n    return n * n\n}"),
        Answer(question: Question.square, summary: "Between return and its value", code: "func square(n: Int) -> Int {\n    return; n * n\n}"),
        Answer(question: Question.square, summary: "Inside a calculation", code: "func square(n: Int) -> Int {\n    return n *; n\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "Before else", code: "func same(a: String, b: String) -> Bool {\n    if a.lowercased() == b.lowercased() {\n        return true\n    }; else {\n        return false\n    }\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "After else", code: "func same(a: String, b: String) -> Bool {\n    if a.lowercased() == b.lowercased() {\n        return true\n    } else; {\n        return false\n    }\n}"),
        Answer(question: Question.doubleNumbers, summary: "After a closure's parameter", code: "let doubled = numbers.map { n in; return n * 2 }"),
        Answer(question: Question.doubleNumbers, summary: "At the start of a closure", code: "let doubled = numbers.map {; $0 * 2 }"),
        Answer(question: Question.doubleNumbers, summary: "In the middle of a range", code: "var doubled = [Int]()\nfor i in 0...;(numbers.count - 1) {\n    doubled.append(numbers[i] * 2)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Between a method and a closure in parentheses", code: "let doubled = numbers.map;({ $0 * 2 })"),
        Answer(question: Question.findTerrys, summary: "Between a method and its arguments", code: #"let terrys = names.filter { $0.hasPrefix;("Terry") }"#),
        Answer(question: Question.playerScore, summary: "After a property observer", code: #"struct Player {\#n    var score: Int {\#n        didSet {\#n            print("The score is now \(score)")\#n        };\#n    }\#n}"#),
        Answer(question: Question.playerScore, summary: "Before a property's observers", code: #"struct Player {\#n    var score: Int; {\#n        didSet {\#n            print("The score is now \(score)")\#n        }\#n    }\#n}"#),
        Answer(question: Question.playerScore, summary: "Before a struct's body", code: #"struct Player; {\#n    var score: Int {\#n        didSet {\#n            print("The score is now \(score)")\#n        }\#n    }\#n}"#)
    ])
    func misplacedSemicolon(answer: Answer) throws {
        #expect(try answer.submit() == .retryableIncorrect, "\(answer.code)")
    }

    @Test("Spacing and semicolons that Swift accepts cannot change a correct answer", arguments: [
        Answer(question: Question.countFives, summary: "No spaces around = or +=", code: "var total=0\nfor number in numbers {\n    if number == 5 {\n        total+=1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "No spaces around == or before a brace", code: "var total = 0\nfor number in numbers{\n    if number==5{\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "A semicolon after every statement", code: "var total = 0;\nfor number in numbers {\n    if number == 5 {\n        total += 1;\n    }\n};\nprint(total);"),
        Answer(question: Question.countFives, summary: "Everything on one line", code: "var total = 0; for number in numbers { if number == 5 { total += 1 } }; print(total)"),
        Answer(question: Question.countFives, summary: "Space before a call's parentheses", code: "var total = 0\nfor number in numbers {\n    if number == 5 {\n        total += 1\n    }\n}\nprint (total)"),
        Answer(question: Question.countFives, summary: "Braces on their own lines", code: "var total = 0\nfor number in numbers\n{\n    if number == 5\n    {\n        total += 1\n    }\n}\nprint(total)"),
        Answer(question: Question.countFives, summary: "Compact closure", code: "print(numbers.filter{$0==5}.count)"),
        Answer(question: Question.countFives, summary: "Choosing between two values", code: "let total = numbers.reduce(0) { $0 + ($1 == 5 ? 1 : 0) }\nprint(total)"),
        Answer(question: Question.countFives, summary: "Choosing between two values without spaces after the question mark", code: "let total = numbers.reduce(0) { $0+($1==5 ?1:0) }\nprint(total)"),
        Answer(question: Question.countFives, summary: "Calculation carried on to the next line", code: "let total = numbers.reduce(0) { $0 +\n    ($1 == 5 ? 1 : 0) }\nprint(total)"),
        Answer(question: Question.square, summary: "Space after a parameter list's opening parenthesis", code: "func square( n: Int) -> Int {\n    return n * n\n}"),
        Answer(question: Question.square, summary: "No spaces around the arrow or the braces", code: "func square(n: Int)->Int{return n*n}"),
        Answer(question: Question.square, summary: "Spaces before colons", code: "func square(n : Int) -> Int {\n    let result : Int = n * n\n    return result\n}"),
        Answer(question: Question.square, summary: "Two statements on one line", code: "func square(n: Int) -> Int {\n    let result = n * n; return result\n}"),
        Answer(question: Question.square, summary: "Semicolons before and after a closing brace", code: "func square(n: Int) -> Int { return n * n; };"),
        Answer(question: Question.sameIgnoringCase, summary: "No spaces around else", code: "func same(a: String, b: String) -> Bool {\n    if a.lowercased() == b.lowercased() {\n        return true\n    }else{\n        return false\n    }\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "No spaces around ==", code: "func same(a: String, b: String) -> Bool {\n    return a.lowercased()==b.lowercased()\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "Negated comparison", code: "func same(a: String, b: String) -> Bool {\n    return !(a.lowercased() != b.lowercased())\n}"),
        Answer(question: Question.sameIgnoringCase, summary: "Semicolon inside a guard's body", code: "func same(a: String, b: String) -> Bool {\n    guard a.lowercased() == b.lowercased() else { return false; }\n    return true;\n}"),
        Answer(question: Question.doubleNumbers, summary: "Compact closure in parentheses", code: "let doubled = numbers.map({$0*2})"),
        Answer(question: Question.doubleNumbers, summary: "Space before a closure in parentheses", code: "let doubled = numbers.map ({ $0 * 2 })"),
        Answer(question: Question.doubleNumbers, summary: "Semicolon at the end of a closure", code: "let doubled = numbers.map { n in return n * 2; }"),
        Answer(question: Question.doubleNumbers, summary: "Generic array type", code: "var doubled: Array<Int> = Array<Int>()\nfor number in numbers {\n    doubled.append(number * 2)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Appending an array without spaces", code: "var doubled = [Int]()\nfor number in numbers {\n    doubled+=[number*2]\n}"),
        Answer(question: Question.doubleNumbers, summary: "Subtraction without spaces after a range", code: "var doubled = [Int]()\nfor i in 0...numbers.count-1 {\n    doubled.append(numbers[i] * 2)\n}"),
        Answer(question: Question.doubleNumbers, summary: "Spaces around a half-open range", code: "var doubled = [Int]()\nfor i in 0 ..< numbers.count {\n    doubled.append(numbers[i] * 2)\n}"),
        Answer(question: Question.evenNumbers, summary: "Spaces around a range", code: "var evens = [Int]()\nfor i in 1 ... 100 {\n    if i%2==0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "Range in parentheses straight after in", code: "var evens = [Int]()\nfor i in(1...100) {\n    if i % 2 == 0 {\n        evens.append(i)\n    }\n}"),
        Answer(question: Question.evenNumbers, summary: "Filtering a range", code: "let evens = (1...100).filter { $0 % 2 == 0 }"),
        Answer(question: Question.findTerrys, summary: "Property on the next line", code: #"let terrys = names.filter {\#n    $0.split(separator: " ")\#n        .first == "Terry"\#n}"#),
        Answer(question: Question.findTerrys, summary: "Property on the next line of a condition", code: #"var terrys = [String]()\#nfor name in names {\#n    if name.split(separator: " ")\#n        .first == "Terry" {\#n        terrys.append(name)\#n    }\#n}"#),
        Answer(question: Question.findTerrys, summary: "Negated guard with semicolons", code: #"var terrys = [String]()\#nfor i in 0..<names.count {\#n    guard !names[i].hasPrefix("Terry") else {\#n        terrys.append(names[i]);\#n        continue;\#n    }\#n    continue;\#n}"#),
        Answer(question: Question.playerScore, summary: "Observers' brace on the next line and semicolons", code: #"struct Player {\#n    var score: Int = 0\#n    {\#n        didSet {\#n            print("The score is now \(score)");\#n        }\#n    };\#n};"#)
    ])
    func validSpacing(answer: Answer) throws {
        #expect(try answer.submit() == .correct, "\(answer.code)")
    }

    /// The questions above only use some of Swift, so these check the rules by themselves. All of them compile.
    @Test("Code that compiles is never turned away for its spacing", arguments: [
        "print([3,1,2].sorted(by: <))",
        "print([3,1,2].reduce(0, +))",
        "let n = [1,2,3,4]\nprint(n[1..<n.count-1], n[(n.count-2)...], n[..<(n.count-1)])",
        "var x = -1\nx = -x\nprint(x)",
        "let a = 1, b = 2\nprint(a - -b)",
        "for i in -3...3 { print(i) }",
        "func f(x: Int) -> Int { return -x }",
        "let flag = true\nif !flag { print(1) }",
        "func f(_ a: inout Int) { a += 1 }\nvar x = 1\nf(&x)\nprint(x)",
        "var a: Int?=nil\nprint(a ?? 0)",
        "let o: Int? = 1\nprint(o!+1)",
        "let o: String? = nil\nprint(o?.count ?? 0)",
        "let a: Any = 1\nlet b = a as? Int\nprint(b ?? 0)",
        "func t() throws -> Int { 1 }\nlet b = try? t()\nprint(b ?? 0)",
        "let x: Int? = 1\nprint(x! != 1)",
        #"var d = ["a": 1]\#nd["a"]! += 1\#nprint(d)"#,
        "struct S { init?(a: Int) { if a < 0 { return nil } } }\nprint(S(a: 1) != nil)",
        "var c: (() -> Void)? = nil\nc?()\nc = { print(1) }\nc!()",
        "let x = 3\nlet y = x > 2\n ? 1\n : 2\nprint(y)",
        "let flag = true\nlet v = flag ? -1 : 1\nprint(v)",
        "let x = 3\nlet y = x\n + 2\nprint(y)",
        "let x = 3\nlet y = x +\n 2\nprint(y)",
        #"let names = ["a"]\#nlet b = names.first?\#n.uppercased()\#nprint(b ?? "")"#,
        "let a: Int? = 1\nprint(a!\n)",
        "var a = Set <Int>()\nprint(a)",
        "var a = Set<\nInt>()\nprint(a)",
        "let d = Dictionary<String, Array<Int>>()\nprint(d)",
        "let handlers = Array<() -> Void>()\nprint(handlers.count)",
        "func f<T: Comparable>(a: T, b: T) -> Bool { a < b }\nprint(f(a: 1, b: 2))",
        "func largest <T: Comparable>(_ a: T, _ b: T) -> T { a > b ? a : b }\nprint(largest(1, 2))",
        "func largest< T: Comparable >(_ a: T, _ b: T) -> T { a > b ? a : b }\nprint(largest(1, 2))",
        "func f(n: Int ...) { print(n) }\nf(n: 1, 2)",
        "func f(n: Int...\n) { print(n) }",
        "let r = 2...\nprint(r)",
        "let r = 1...; print(r)",
        "enum E { case a, b }\nlet e = E.a\nprint(e == .a)",
        "enum E { case a, b }\nfunc f(x: E) {}\nf(x:.a)",
        "func f()->Int { 1 }\nprint(f())",
        "let c: (Int)->Int = { $0 * 2 }\nprint(c(2))",
        "struct V { var x = 0\n static func + (a: V, b: V) -> V { V(x: a.x + b.x) }\n static func ==(a: V, b: V) -> Bool { a.x == b.x }\n static prefix func - (a: V) -> V { V(x: -a.x) } }",
        #"let s = ";"; let t = "a;b"; print(s + t)"#,
        #"let s = "http://x.y // not; a comment"; print(s)"#,
        #"let s = """\#n a = b;; c=d ?\#n """\#nprint(s)"#,
        #"let a = 1\#nprint("\(a+1) \(a == 1 ? "y" : "n")")"#,
        "protocol P { func f(); func g(); init(a: Int); var a: Int { get } }",
        "var i = 0\nrepeat { i += 1 } while i < 3; print(i)",
        "var i = 0\nif i == 0 { print(0) }\nwhile i < 3 { i += 1; print(i) }; print(9)",
        "let a = 1\nswitch a { case 1: print(1); print(2); default: break }; print(3)",
        #"enum E: String { case a = "x"; case b; func f() { print(1); print(2) } }"#,
        "struct S { var a = 1 { didSet { print(a); print(oldValue) } }; var b = 2 }",
        "func wait(for n: Int) {}\nwait(for: 1); print(2)",
        "#if DEBUG\nprint(1); print(2)\n#endif\nprint(3); print(4)",
        "struct S { var a: Int\n init(a: Int) { self.a = a }\n init() { self.init(a: 1); print(2) } }",
        "var a = 1, b = 2\nprint(a); (a, b) = (b, a)\nprint(a, b)",
        "enum E: Error { case a }\nfunc t() throws {}\ndo { try t(); print(1) } catch { print(error); }; print(2)",
        "import Foundation;\nprint(1)",
        "let a = 1\nif a == 1 { print(1); } else if a == 2 { print(2); } else { print(3); }; print(4)",
        "func f(x: Int?) { guard let x else { print(0); return }; print(x) }",
        "func f() {\n print(1)\n return;\n}",
        "func f(x: Int) {\n switch x {\n case 1: return;\n default: print(2)\n }\n}",
        "let Count = 3, limit = 9, x = 2\nif Count < limit && x >= 0 { print(1) }",
        "let Count = 3, limit = 9, x = 2\nif Count < limit, x > -1 { print(1) }",
        "func f() async -> Int { 1 }\nfunc g() async { let x = await -f(); print(x) }",
        "func get(_ c: () -> Void) { c() }\nfunc f() { get { print(1) }; print(2) }",
        "let 😀 = 1; print(😀)",
        "let `in` = 1; print(`in`)",
        "var x: Int? = 1\nx!=5\nprint(x ?? 0)",
        "let numbers = [1]\nprint(numbers .count, numbers\n.count)",
        "let numbers = [1]\nprint(numbers . count, numbers\n    . count)",
        "enum E { case a }\nfunc f(_ e: E) {}\nf(. a)",
        #"print(["a"].map(\.count), 1.5 + 2.0)"#
    ])
    func compilingCode(code: String) {
        #expect(FreeCodingEvaluator().hasValidSpacing(code), "\(code)")
    }

    /// None of these compile, and in each one a space or a semicolon is the reason.
    @Test("Spacing and semicolons that stop code compiling are caught", arguments: [
        "var a: Int ? = nil\nprint(a ?? 0)",
        "let o: Int? = 1\nprint(o! +1)",
        "func f(_ a: inout Int) { a += 1 }\nvar x = 1\nf(& x)\nprint(x)",
        "var x=1\nx=-1\nprint(x)",
        "var x = - 1\nprint(x)",
        "let a = 1, b = 2\nprint(a< b)",
        "enum E { case a, b }\nlet e = E.a\nprint(e ==.a)",
        "enum E { case a, b }\nvar e: E =.a\nprint(e)",
        #"print("a" +"b")"#,
        "let x: Int? = 1\nprint(x !=nil)",
        "let x: Int? = 1\nprint(x??0)",
        "print([1,2,3][... 1])",
        "let names = [1, 2, 3]\nprint(names[1 ...])",
        "let a: Any = 1\nlet b = a as ? Int\nprint(b ?? 0)",
        "func t() throws -> Int { 1 }\nlet b = try ? t()\nprint(b ?? 0)",
        "print(10 %3)",
        "func f(x: Int) -> Int { return-x }",
        "let a: Int? = 1\nprint(a !\n)",
        "let a = true\nprint(!\na)",
        "let a: Array<Int>= []",
        "let x = 1\nswitch x {\ncase 1:; print(1)\ndefault: break\n}",
        "let a = 1;;\nprint(a)",
        "let a = 1; ;\nprint(a)",
        "func f() { ; }",
        "let a = 1\nif a == 1 { print(1) } else ; { print(2) }",
        "let c = { (a: Int) in; print(a) }",
        "let numbers = [1]\nfor index in 0...;(numbers.count - 1) { print(index) }",
        "let numbers = [1]\nfor index in 0...\n(numbers.count - 1) { print(index) }",
        "for i in 1...3; { print(i) }",
        "for ;i in 1...3 { print(i) }",
        "for i; in 1...3 { print(i) }",
        "let x = true\nif x; { print(1) }",
        "func f(x: Bool) { guard x; else { return }\n print(1) }",
        "var i = 0\nwhile i < 3; { i += 1 }",
        "let x = 1\nswitch x; {\ndefault: break\n}",
        "func f(); { print(1) }",
        "func f() ; -> Int { 1 }",
        "struct S; { var a = 1 }",
        "struct ;S { var a = 1 }",
        "let ;x = 1\nprint(x)",
        "var x; = 1\nprint(x)",
        "let x = ;1\nprint(x)",
        "enum E: Error { case a }\nfunc t() throws {}\ndo { try t() }; catch { print(error) }",
        "let a: Any = 1\nlet b = a ;as? Int",
        "func f() -> () -> Void {\n return ;{ print(1) }\n}",
        "struct S { var x = 0\n var a: Int { get { x }; set { x = newValue } } }",
        "let numbers = [1]\nprint(numbers. count)",
        "let numbers = [1]\nprint(numbers.\ncount)",
        "print(1. 5)",
        "let t = (1, 2)\nprint(t. 0)",
        "let o: [Int]? = [1]\nprint(o?. count ?? 0)",
        "let N = 3, x = 2\nprint(N< 5 && x >3)",
        #"let s = """\#na\#n""" +"b""#
    ])
    func nonCompilingCode(code: String) {
        #expect(FreeCodingEvaluator().hasValidSpacing(code) == false, "\(code)")
    }
}
