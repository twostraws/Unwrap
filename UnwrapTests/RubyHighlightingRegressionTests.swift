//
//  RubyHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Ruby highlighting regressions")
struct RubyHighlightingRegressionTests {
    @Test("Bare super and yield can take regex arguments or participate in division", arguments: [
        HighlightingCase("class Half < Shape\n  def area\n    super / 2\n  end\nend\nputs 42", ["/": .operator, "2": .number, "end": .keyword, "42": .number]),
        HighlightingCase("x = super/2\nputs 42", ["/": .operator, "42": .number]),
        HighlightingCase("x = yield / 2\nputs 42", ["/": .operator, "42": .number]),
        HighlightingCase("super /ab+c/i", ["/ab+c/i": .regex]),
        HighlightingCase("yield /word/", ["/word/": .regex]),
        HighlightingCase("return /a b/", ["/a b/": .regex])
    ])
    func keywordDivision(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Method punctuation belongs to the name, while comparisons and assignments stay separate",
        arguments: [
            HighlightingCase("def prêt?(nom) = nom.valid?", ["prêt?": .function, "valid?": .function, "=": .operator]),
            HighlightingCase("user&.save! unless user.nil? || user.name == nil", ["&.": .operator, "save!": .function, "nil?": .function, "nil": .keyword]),
            HighlightingCase("value&.nil?", ["&.": .operator, "nil?": .function]),
            HighlightingCase("return nil if nil?", ["nil": .keyword, "nil?": .function]),
            HighlightingCase("def self.title=(text)\n @title = text\nend", ["title=": .function, "@title": .variable]),
            HighlightingCase("def self.build = new", ["self": .keyword, "build": .function, "=": .operator]),
            HighlightingCase("def []=(key, value)\nend", ["[]=": .function, "key": .identifier]),
            HighlightingCase("def self.[](name) = fetch(name)", ["[]": .function, "fetch": .function]),
            HighlightingCase("def <=>(other) = @id <=> other.id", ["<=>": .function, "@id": .variable]),
            HighlightingCase("items.each do |item|\n puts item.class\nend", ["each": .function, "puts": .builtin, "class": .function]),
            HighlightingCase("people.each { |p| puts p.name }", ["p": .identifier, "puts": .builtin, "name": .function]),
            HighlightingCase("p = 2\nload = p\nwarn 'done'", ["p": .identifier, "load": .identifier, "warn": .builtin]),
            HighlightingCase("p :example, 42", ["p": .builtin, ":example": .string, "42": .number]),
            HighlightingCase("if defined?(@@count) && name!=nil", ["defined?": .keyword, "@@count": .variable, "name": .identifier, "!=": .operator]),
            HighlightingCase("require_relative 'lib'\nraise ArgumentError, __FILE__", ["require_relative": .builtin, "raise": .builtin, "ArgumentError": .builtin, "__FILE__": .keyword]),
            HighlightingCase("count=0d100ri + 1.5r + 2i\n0xdec.even?", ["count": .identifier, "0d100ri": .number, "1.5r": .number, "2i": .number, "0xdec": .number, "even?": .function])
        ]
    )
    func methods(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Symbols, hash labels, namespace separators and global variables have distinct boundaries",
        arguments: [
            HighlightingCase("attr_accessor :name, :âge", ["attr_accessor": .builtin, ":name": .string, ":âge": .string]),
            HighlightingCase("people.select(&:active?).map(&:name)", [":active?": .string, ":name": .string]),
            HighlightingCase("[:class, :true, :[]=, :+, :value=]", [":class": .string, ":true": .string, ":[]=": .string, ":+": .string, ":value=": .string]),
            HighlightingCase(##"{:key=>1, :'a b' => :"#{name}"}"##, [":key": .string, "=>": .operator, ":'a b'": .string, ":\"": .string, "#{": .operator, "name": .identifier, "}": .operator, "\"": .string]),
            HighlightingCase("send(to: :all, class: Admin::User, enabled:true)", ["to": .property, ":all": .string, "class": .property, "::": .operator, "User": .className, "enabled": .property, "true": .boolean]),
            HighlightingCase("ok ? :success : :failure", ["?": .operator, ":success": .string, ":": .operator, ":failure": .string]),
            HighlightingCase("config = { ready?: true, saved!: false }", ["ready?": .property, "saved!": .property, "true": .boolean]),
            HighlightingCase("warn $!, $?, $~, $&, $1, $LOAD_PATH, $-w", ["$!": .variable, "$?": .variable, "$~": .variable, "$&": .variable, "$1": .variable, "$LOAD_PATH": .variable, "$-w": .variable])
        ]
    )
    func symbols(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Percent and quoted literals respect nesting, interpolation, escapes and following code",
        arguments: [
            HighlightingCase(#"a = %q{a {b} \} c} # tail"#, [#"%q{a {b} \} c}"#: .string, "# tail": .comment]),
            HighlightingCase(#"puts %Q[Hi #{user["name"]}]"#, ["%Q[Hi ": .string, "#{": .operator, "user": .identifier, "\"name\"": .string, "}": .operator, "]": .string]),
            HighlightingCase(#"%w(one two\ words) + %W[#{x} y]"#, [#"%w(one two\ words)"#: .string, "%W[": .string, "#{": .operator, "x": .identifier, "}": .operator, " y]": .string]),
            HighlightingCase("names = %i[one two] + %I<#{key} id>", ["%i[one two]": .string, "%I<": .string, "#{": .operator, "key": .identifier, "}": .operator, " id>": .string]),
            HighlightingCase("values = [%s|hello there|, %x(echo #ok), %(plain)]", ["%s|hello there|": .string, "%x(echo #ok)": .string, "%(plain)": .string]),
            HighlightingCase("total = 7%(n + 1)\ncount %= 2", ["%": .operator, "n": .identifier, "%=": .operator]),
            HighlightingCase("value = %Q{unterminated \\", ["%Q{unterminated \\": .string]),
            HighlightingCase("text = 'un\r\n# deux' # fin", ["'un\r\n# deux'": .string, "# fin": .comment]),
            HighlightingCase(##"puts "Hello #{user.fetch("name", "guest")}" # done"##, ["\"Hello ": .string, "#{": .operator, "user": .identifier, "fetch": .function, "\"name\"": .string, "\"guest\"": .string, "}": .operator, "\"": .string, "# done": .comment]),
            HighlightingCase(#"[?\x41, ?\u03BB, ?\u{1D11E}, ?\101]"#, [#"?\x41"#: .string, #"?\u03BB"#: .string, #"?\u{1D11E}"#: .string, #"?\101"#: .string]),
            HighlightingCase(#"chars = [?#, ?\n, ?é] # end"#, ["?#": .string, #"?\n"#: .string, "?é": .string, "# end": .comment])
        ]
    )
    func strings(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Regex delimiters and match operators are distinct from division",
        arguments: [
            HighlightingCase(#"value=~/a\/b\d+/im && total / 2"#, ["=~": .operator, #"/a\/b\d+/im"#: .regex, "/": .operator, "2": .number]),
            HighlightingCase("if path!~ /foo/ then done! end", ["path": .identifier, "!~": .operator, "/foo/": .regex, "done!": .function]),
            HighlightingCase("value.scan /[a-z]+/i do |match|", ["scan": .function, "/[a-z]+/i": .regex]),
            HighlightingCase("s = %r{^/users/\\d{2,4}$}ix.match(path)", [#"%r{^/users/\d{2,4}$}ix"#: .regex, "match": .function]),
            HighlightingCase("value /= 3\r\n/^ok$/ === result", ["/=": .operator, "/^ok$/": .regex, "===": .operator, "result": .identifier]),
            HighlightingCase("n = 8\nhalf = n /2\nputs half", ["/": .operator, "2": .number, "puts": .builtin, "half": .identifier]),
            HighlightingCase("ratio = values.sum / values.size / 2", ["/": .operator, "size": .function, "2": .number])
        ]
    )
    func regularExpressions(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }

    @Test(
        "Heredocs, embedded documentation and data sections respect line boundaries",
        arguments: [
            HighlightingCase("text = <<~TEXT\r\n  # literal\r\n  TEXT\r\nputs text", ["<<~TEXT\r\n  # literal\r\n  TEXT": .string, "puts": .builtin]),
            HighlightingCase("puts <<-'END'\n#{ignored}\n  END\nreturn", ["<<-'END'\n#{ignored}\n  END": .string, "return": .keyword]),
            HighlightingCase("s = <<DOC\n DOC\nDOCx\nDOC\ntrue", ["<<DOC\n DOC\nDOCx\nDOC": .string, "true": .boolean]),
            HighlightingCase("s = <<~DOC.strip\n  abc\nDOC\nfalse", ["<<~DOC": .string, "strip": .function, "abc\nDOC": .string, "false": .boolean]),
            HighlightingCase("call(<<A, <<B)\n# one\nA\n# two\nB\ntrue", ["<<A": .string, "<<B": .string, "# one\nA": .string, "# two\nB": .string, "true": .boolean]),
            HighlightingCase("s = <<~DOC\n# not closed", ["<<~DOC\n# not closed": .string]),
            HighlightingCase("mask = 1 <<SHIFT\nitems << item", ["<<": .operator, "SHIFT": .className, "item": .identifier]),
            HighlightingCase("n=begin\n  1\nend", ["=": .operator, "begin": .keyword, "1": .number, "end": .keyword]),
            HighlightingCase("=begin notes\r\n =end\r\n=ending\r\n=end done\r\ntrue", ["=begin notes\r\n =end\r\n=ending\r\n=end done": .comment, "true": .boolean]),
            HighlightingCase("puts DATA.read\n__END__\nif name\n# raw", ["__END__\nif name\n# raw": .comment])
        ]
    )
    func lineBoundaries(_ sample: HighlightingCase) throws {
        try sample.check(.ruby)
    }
}
