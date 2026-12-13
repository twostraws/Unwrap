//
//  LuaHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Lua highlighting regressions")
struct LuaHighlightingRegressionTests {
    @Test("Long strings and comments close only at the opening bracket level", arguments: [
        HighlightingCase("local s = [==[α ]] ]=] ]===] β]==] .. tail", ["[==[α ]] ]=] ]===] β]==]": .string, "tail": .identifier]),
        HighlightingCase("--[==[ first\r\n--[[ second ]]\r\n]==]return true", ["--[==[ first\r\n--[[ second ]]\r\n]==]": .comment, "return": .keyword, "true": .boolean]),
        HighlightingCase("--[====[ ]=] ]===] ]====]print(1)", ["--[====[ ]=] ]===] ]====]": .comment, "print": .builtin]),
        HighlightingCase("s = [=[\\]=] .. [[--no comment]]", ["[=[\\]=]": .string, "[[--no comment]]": .string]),
        HighlightingCase("s = [==[]]==]--tail", ["[==[]]==]": .string, "--tail": .comment]),
        HighlightingCase("s = [==[unclosed\n]=] return false", ["[==[unclosed\n]=] return false": .string]),
        HighlightingCase("--[==[unfinished\r\nreturn 2", ["--[==[unfinished\r\nreturn 2": .comment]),
        HighlightingCase("--[== interrupted\r\nlocal a = list[key]", ["--[== interrupted": .comment, "local": .keyword, "list": .identifier, "key": .identifier]),
        HighlightingCase("---[[ disabled\nrun()\n--]]", ["---[[ disabled": .comment, "run": .function, "--]]": .comment])
    ])
    func longBrackets(_ sample: HighlightingCase) throws {
        try sample.check(.lua)
    }

    @Test("Quoted strings skip only escaped line breaks or whitespace after a z escape", arguments: [
        HighlightingCase("s = \"café\\z  \r\n\t\n --text\" --ok", ["\"café\\z  \r\n\t\n --text\"": .string, "--ok": .comment]),
        HighlightingCase("s = 'a\\z\n b\\'c' .. done", ["'a\\z\n b\\'c'": .string, "done": .identifier]),
        HighlightingCase("s = 'ab\\\r\ncd' --ok", ["'ab\\\r\ncd'": .string, "--ok": .comment]),
        HighlightingCase("s = 'ab\\\\z\nlocal n = 1", ["'ab\\\\z": .string, "local": .keyword]),
        HighlightingCase(#"s = "a\"b\\c\x2a\u{3bb}" --ok"#, [#""a\"b\\c\x2a\u{3bb}""#: .string, "--ok": .comment]),
        HighlightingCase("s = 'unfinished\\", ["'unfinished\\": .string])
    ])
    func quotedStrings(_ sample: HighlightingCase) throws {
        try sample.check(.lua)
    }

    @Test("Calls accept a table or string argument and distinguish the receiver from the method", arguments: [
        HighlightingCase("function model.row:print(...) return self.type end", ["model": .identifier, "row": .property, "print": .function, "...": .operator, "type": .property]),
        HighlightingCase("function player.move(x) return x end", ["player": .identifier, "move": .function, "x": .identifier]),
        HighlightingCase("local function type(x) return x end", ["type": .function, "x": .identifier]),
        HighlightingCase("log 'hello'\napp:write\"world\"", ["log": .function, "write": .function, "'hello'": .string, "\"world\"": .string]),
        HighlightingCase("render { text = 'OK', enabled = true }", ["render": .function, "text": .property, "enabled": .property, "true": .boolean]),
        HighlightingCase("app.run[==[code]==]", ["app": .identifier, "run": .function, "[==[code]==]": .string]),
        HighlightingCase("record:send --[=[ note ]=] [[payload]]", ["send": .function, "--[=[ note ]=]": .comment, "[[payload]]": .string]),
        HighlightingCase("handle -- note\r\n(value)", ["handle": .function, "-- note": .comment, "value": .identifier]),
        HighlightingCase("return obj.print(x), obj.string, obj:load()", ["print": .function, "string": .property, "load": .function]),
        HighlightingCase("return names['one'], items[ [=[key]=] ]", ["names": .identifier, "'one'": .string, "items": .identifier, "[=[key]=]": .string]),
        HighlightingCase("require 'tools'\nprint [[hello]]", ["require": .builtin, "print": .builtin, "[[hello]]": .string])
    ])
    func calls(_ sample: HighlightingCase) throws {
        try sample.check(.lua)
    }

    @Test("Names in declarations, labels and table fields keep their Lua roles", arguments: [
        HighlightingCase("local value <const>, file <close> = 1, io.open(path)", ["const": .attribute, "close": .attribute, "io": .builtin, "open": .function]),
        HighlightingCase("if count < close and const > limit then return end", ["close": .identifier, "const": .identifier]),
        HighlightingCase("local print, type = a, b", ["print": .identifier, "type": .identifier]),
        HighlightingCase("function app.handlers:open(type, arg, ...) end", ["handlers": .property, "open": .function, "type": .identifier, "arg": .identifier]),
        HighlightingCase("local f = function -- note\n (print, string) end", ["function": .keyword, "print": .identifier, "string": .identifier]),
        HighlightingCase("for type, value in pairs(items) do print(value) end", ["type": .identifier, "pairs": .builtin, "print": .builtin]),
        HighlightingCase("return { type = 'file', print = f; active = x == y }", ["type": .property, "print": .property, "active": .property, "x": .identifier, "==": .operator]),
        HighlightingCase("return { worker = function() local answer = 42 return answer end, x == y }", ["worker": .property, "answer": .identifier, "x": .identifier]),
        HighlightingCase("::print:: goto print", ["::": .operator, "print": .identifier, "goto": .keyword]),
        HighlightingCase("return _G, _ENV, _VERSION, loadfile(arg[1])", ["_G": .builtin, "_ENV": .builtin, "_VERSION": .builtin, "loadfile": .builtin, "arg": .builtin])
    ])
    func names(_ sample: HighlightingCase) throws {
        try sample.check(.lua)
    }

    @Test("Lua operators, numbers and script headers retain their boundaries", arguments: [
        HighlightingCase("#!/usr/bin/env lua\r\nreturn #items // 2", ["#!/usr/bin/env lua": .comment, "#": .operator, "items": .identifier, "//": .operator]),
        HighlightingCase("if x ~= nil then return x ~ y end", ["~=": .operator, "nil": .keyword, "~": .operator, "y": .identifier]),
        HighlightingCase("return first..last .. suffix .. t.field", ["..": .operator, "last": .identifier, "suffix": .identifier, "t": .identifier, "field": .property]),
        HighlightingCase("return (mask << 2) & 0xff | (value >> 1)", ["<<": .operator, "&": .operator, "0xff": .number, "|": .operator, ">>": .operator]),
        HighlightingCase("return 0x.8p+2, .25e-3, 3.e+2, 42.", ["0x.8p+2": .number, ".25e-3": .number, "3.e+2": .number, "42.": .number])
    ])
    func operators(_ sample: HighlightingCase) throws {
        try sample.check(.lua)
    }
}
