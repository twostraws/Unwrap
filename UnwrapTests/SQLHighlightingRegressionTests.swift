//
//  SQLHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("SQL highlighting in context")
struct SQLHighlightingRegressionTests {
    @Test("SQL Server temporary tables in lists, DML and index targets", arguments: [
        HighlightingCase("SELECT * FROM #a, #b WHERE x = 1", ["#a": .identifier, "#b": .identifier, "WHERE": .keyword, "1": .number]),
        HighlightingCase("SELECT * FROM #a AS x, #b AS y WHERE x.id = y.id", ["#b": .identifier, "WHERE": .keyword]),
        HighlightingCase("SELECT * FROM orders, #b WHERE id = 1", ["#b": .identifier, "WHERE": .keyword]),
        HighlightingCase("SELECT * FROM (SELECT a, #comment\n b FROM orders) t, #b WHERE id = 1", ["#comment": .comment, "#b": .identifier, "WHERE": .keyword]),
        HighlightingCase("SELECT * FROM #a, ##b, #c WHERE ok = 1", ["##b": .identifier, "#c": .identifier, "WHERE": .keyword]),
        HighlightingCase("CREATE CLUSTERED INDEX IX ON #Temp (Id);", ["#Temp": .identifier, "Id": .identifier]),
        HighlightingCase("INSERT #items VALUES (1)", ["#items": .identifier, "VALUES": .keyword]),
        HighlightingCase("DELETE #items WHERE x = 1", ["#items": .identifier, "WHERE": .keyword]),
        HighlightingCase("MERGE #dest USING ##src ON #dest.id = ##src.id", ["#dest": .identifier, "##src": .identifier, "ON": .keyword]),
        HighlightingCase("#comment\nSELECT a, #comment here\n b FROM t", ["#comment": .comment, "#comment here": .comment, "FROM": .keyword]),
        HighlightingCase("SELECT * FROM # some note\n items", ["# some note": .comment])
    ])
    func temporaryTablePositions(_ sample: HighlightingCase) throws {
        try sample.check(.sql)
    }

    @Test("SQL literal boundaries include prefixes, doubled quotes and line breaks", arguments: [
        "'O''Brien\r\n-- not a comment'",
        #"'C:\data\'"#,
        #"E'it\'s \\ready'"#,
        "n'café''s'",
        "X'FF00'",
        "b'1011'",
        #"U&'d\0061t'"#,
        "$$BEGIN\n  SELECT 'it''s ok'; -- body\nEND$$",
        "$Fn_2$SELECT $1, $fn_2$, $$inner$$;\r\n$Fn_2$",
        "$値$'unbalanced /*$値$",
        "q'[It's a test]'"
    ])
    func literals(_ literal: String) throws {
        try HighlightingCase("SELECT \(literal) AS result", [literal: .string, "AS": .keyword, "result": .identifier])
            .check(.sql)
    }

    @Test("Quoted names and bind parameters retain their boundaries", arguments: [
        HighlightingCase(#"SELECT "first""name" FROM "order""s""#, [#""first""name""#: .identifier, #""order""s""#: .identifier]),
        HighlightingCase("SELECT `escaped``name`, t.`order` FROM `group` t", ["`escaped``name`": .identifier, "`order`": .property, "`group`": .identifier]),
        HighlightingCase("SELECT [a]].b], u.[Last Name] FROM [Order] u", ["[a]].b]": .identifier, "[Last Name]": .property, "[Order]": .identifier]),
        HighlightingCase(#"SELECT U&"d\0061t", "t"."from" FROM "t""#, [#"U&"d\0061t""#: .identifier, #""from""#: .property]),
        HighlightingCase("SELECT a[2], ARRAY[10,20], [column] FROM t", ["2": .number, "10": .number, "20": .number, "[column]": .identifier]),
        HighlightingCase("SELECT 1+[delta] FROM ledger WHERE id=[reference]", ["[delta]": .identifier, "[reference]": .identifier]),
        HighlightingCase("SELECT ARRAY[[1,2],[3,4]], a[5:9], [x]]y] FROM t", ["3": .number, "4": .number, ":": .operator, "9": .number, "[x]]y]": .identifier, "FROM": .keyword]),
        HighlightingCase("SELECT naïve$tag$, $1::int, $customer", ["naïve$tag$": .identifier, "$1": .variable, "::": .operator, "int": .builtin, "$customer": .variable]),
        HighlightingCase("INSERT INTO records(id, score) VALUES (?, ?12)", ["records": .identifier, "?": .variable, "?12": .variable]),
        HighlightingCase("SET @total := :金額 + :1 + @@ROWCOUNT", ["@total": .variable, ":=": .operator, ":金額": .variable, ":1": .variable, "@@ROWCOUNT": .variable])
    ])
    func namesAndParameters(_ sample: HighlightingCase) throws {
        try sample.check(.sql)
    }

    @Test("Comments and operators preserve the next expression", arguments: [
        HighlightingCase("/* a /* b */ c */ SELECT 1 -- note\r\nFROM t", ["/* a /* b */ c */": .comment, "-- note": .comment, "FROM": .keyword]),
        HighlightingCase("# comment\r\nSELECT * FROM #items", ["# comment": .comment, "SELECT": .keyword, "#items": .identifier]),
        HighlightingCase("SELECT #local.id, ##global.name FROM t", ["#local": .identifier, "id": .property, "##global": .identifier, "name": .property, "FROM": .keyword]),
        HighlightingCase("/*!40101 SET NAMES utf8 */ SELECT 1", ["/*!40101 SET NAMES utf8 */": .comment, "SELECT": .keyword]),
        HighlightingCase("SELECT doc #>> '{a,b}', doc #> '{x}', doc #- '{y}'", ["#>>": .operator, "#>": .operator, "#-": .operator]),
        HighlightingCase("SELECT 12 # 3, '{}'::jsonb ? 'a', :id", ["#": .operator, "3": .number, "?": .operator, ":id": .variable]),
        HighlightingCase("WHERE doc->>'name' <> :key AND payload @> '{}'", ["->>": .operator, "<>": .operator, ":key": .variable, "@>": .operator]),
        HighlightingCase("WHERE doc ? 'id' AND doc ?| ARRAY['name'] AND doc ?& ARRAY['age']", ["?": .operator, "?|": .operator, "?&": .operator, "'age'": .string]),
        HighlightingCase("WHERE title !~* 'draft' AND a <=> b", ["!~*": .operator, "<=>": .operator]),
        HighlightingCase("SELECT .5e2, 1.e-4, 10. FROM t", [".5e2": .number, "1.e-4": .number, "10.": .number, "FROM": .keyword])
    ])
    func boundaries(_ sample: HighlightingCase) throws {
        try sample.check(.sql)
    }

    @Test("SQL clauses, types, table names and calls have distinct roles", arguments: [
        HighlightingCase("CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY, price DECIMAL(8,2))", ["users": .identifier, "IF": .keyword, "INTEGER": .builtin, "DECIMAL": .builtin]),
        HighlightingCase("CREATE TABLE items(owner_id BIGINT REFERENCES owners(id))", ["items": .identifier, "BIGINT": .builtin, "owners": .identifier]),
        HighlightingCase("CREATE INDEX owner_idx ON items(owner_id)", ["owner_idx": .identifier, "items": .identifier]),
        HighlightingCase("INSERT INTO public.items(id) VALUES (util.next_id())", ["items": .property, "next_id": .function]),
        HighlightingCase("WHERE EXISTS (SELECT (amount IS NULL) FROM balances)", ["EXISTS": .keyword, "SELECT": .keyword]),
        HighlightingCase("SELECT COUNT /* distinct people */ (DISTINCT id), render -- next\r\n(id) FROM t", ["COUNT": .builtin, "render": .function, "-- next": .comment, "FROM": .keyword]),
        HighlightingCase("CREATE TABLE events(name CHARACTER VARYING(40), at TIMESTAMP WITH TIME ZONE, score DOUBLE PRECISION)", ["CHARACTER": .builtin, "VARYING": .builtin, "TIMESTAMP": .builtin, "ZONE": .keyword, "PRECISION": .builtin]),
        HighlightingCase("WITH RECURSIVE nums(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM NUMS)", ["RECURSIVE": .keyword, "nums": .identifier, "UNION": .keyword]),
        HighlightingCase("SELECT row_number() OVER (PARTITION BY team ORDER BY points DESC) AS rank", ["row_number": .builtin, "OVER": .keyword, "PARTITION": .keyword, "rank": .identifier]),
        HighlightingCase("SUM(x) FILTER (WHERE active) OVER (ROWS BETWEEN 1 PRECEDING AND CURRENT ROW)", ["SUM": .builtin, "FILTER": .keyword, "ROWS": .keyword, "PRECEDING": .keyword, "CURRENT": .keyword, "ROW": .keyword]),
        HighlightingCase("SELECT t.count, t.key, t.true, length, LeNgTh(name), render(id) FROM users t", ["count": .property, "key": .property, "true": .property, "length": .identifier, "LeNgTh": .builtin, "render": .function]),
        HighlightingCase("SELECT left(label, 1), COUNT(*) AS count FROM a LEFT JOIN b ON a.id=b.id", ["left": .builtin, "COUNT": .builtin, "count": .identifier, "LEFT": .keyword, "JOIN": .keyword]),
        HighlightingCase("SELECT CAST(amount AS numeric), NOW() FROM sales ORDER BY id LIMIT 10 OFFSET 20", ["CAST": .builtin, "numeric": .builtin, "NOW": .builtin, "OFFSET": .keyword])
    ])
    func expressions(_ sample: HighlightingCase) throws {
        try sample.check(.sql)
    }

    @Test("Unfinished SQL remains a single token through the end of the fragment", arguments: [
        HighlightingCase("DO $body$BEGIN\r\n  SELECT '", ["$body$BEGIN\r\n  SELECT '": .string]),
        HighlightingCase("SELECT 'line\nnext", ["'line\nnext": .string]),
        HighlightingCase("SELECT [odd]]name", ["[odd]]name": .identifier]),
        HighlightingCase("/* open /* closed */ tail", ["/* open /* closed */ tail": .comment])
    ])
    func incomplete(_ sample: HighlightingCase) throws {
        try sample.check(.sql)
    }
}
