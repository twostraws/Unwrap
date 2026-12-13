//
//  ObjectiveCHighlightingRegressionTests.swift
//  UnwrapTests
//

import Testing
@testable import Unwrap

@Suite("Objective-C highlighting in context")
struct ObjectiveCHighlightingRegressionTests {
    @Test("Pragmas between method declarations cannot change how selectors are parsed", arguments: [
        "@implementation A\n- (void)first {}\n#pragma mark - More\n- (void)second {}\n@end",
        "@interface A : NSObject\n- (void)first;\n#pragma mark Notes\n+ (id)second:(id)x;\n@end",
        "@implementation A\n- (void)first {}\n# pragma mark - (Unmatched\n- (void)second {}\n@end"
    ])
    func methodAfterPragma(_ source: String) throws {
        try HighlightingCase(source, ["first": .function, "second": .function]).check(.objectiveC)
    }

    @Test("Imports, declarations and contextual attributes", arguments: [
        HighlightingCase("#import <Foundation/Foundation.h>\r\n@import UIKit;", [
            "#import": .directive, "<Foundation/Foundation.h>": .string, "@import": .keyword, "UIKit": .className
        ]),
        HighlightingCase("#if defined(DEBUG)\n#define LOG(x) NSLog(@\"%@\", x)\n#endif", [
            "defined": .keyword, "LOG": .function, "NSLog": .function, "@\"%@\"": .string
        ]),
        HighlightingCase("@interface greeter : NSObject <NSCopying>\n@end", [
            "@interface": .keyword, "greeter": .className, "NSObject": .className, "NSCopying": .className
        ]),
        HighlightingCase("@implementation NSString (extras)\n@end", [
            "@implementation": .keyword, "NSString": .className, "extras": .className
        ]),
        HighlightingCase("@class first, second; @protocol delegate; int value;", [
            "first": .className, "second": .className, "delegate": .className, "value": .identifier
        ]),
        HighlightingCase("[obj conformsToProtocol:@protocol(listener)];", [
            "conformsToProtocol": .function, "@protocol": .keyword, "listener": .className
        ]),
        HighlightingCase("@property (nonatomic, copy, nullable) NSString *title;", [
            "@property": .keyword, "nonatomic": .attribute, "copy": .attribute, "nullable": .attribute, "title": .property
        ]),
        HighlightingCase("@property (class, getter=isReady, setter=setReady:) BOOL ready;", [
            "class": .attribute, "getter": .attribute, "isReady": .selector, "setter": .attribute,
            "setReady": .selector, "BOOL": .builtin, "ready": .property
        ]),
        HighlightingCase("@property (copy) void (^finished)(BOOL success);", [
            "copy": .attribute, "^": .operator, "finished": .property, "success": .identifier
        ]),
        HighlightingCase("typedef void (^completion)(id value); completion callback;", [
            "typedef": .keyword, "completion": .className, "value": .identifier, "callback": .identifier
        ]),
        HighlightingCase("typedef NS_ENUM(NSInteger, State) { StateIdle, StateReady };", [
            "typedef": .keyword, "NS_ENUM": .builtin, "State": .className
        ]),
        HighlightingCase("@property (weak) IBOutlet UIButton *button; - (IBAction)accept:(id)sender;", [
            "weak": .attribute, "IBOutlet": .attribute, "button": .property, "IBAction": .attribute,
            "accept": .function, "sender": .identifier
        ]),
        HighlightingCase("@synthesize name = _name; @dynamic title;", [
            "name": .property, "_name": .identifier, "title": .property
        ]),
        HighlightingCase("- (void)send:(nullable id)value to:(id<NSCopying>)target;", [
            "send": .function, "nullable": .keyword, "value": .identifier, "to": .function, "target": .identifier
        ]),
        HighlightingCase("+ (instancetype)shared; - (NSString *)description;", [
            "instancetype": .keyword, "shared": .function, "description": .function
        ]),
        HighlightingCase("- (void)openURL:(NSURL *)URL { NSLog(@\"%@\", NSStringFromSelector(_cmd)); }", [
            "openURL": .function, "NSURL": .className, "URL": .identifier, "NSStringFromSelector": .function, "_cmd": .builtin
        ]),
        HighlightingCase("- (void)perform:(void (^)(id result))completion { completion(nil); }", [
            "perform": .function, "result": .identifier, "completion": .identifier, "nil": .builtin
        ]),
        HighlightingCase("__weak typeof(self) weakSelf = self; __block int count = 0;", [
            "__weak": .keyword, "typeof": .keyword, "self": .keyword, "__block": .keyword
        ]),
        HighlightingCase("id _Nullable object = (__bridge_transfer id)pointer; Class cls = Nil;", [
            "_Nullable": .keyword, "__bridge_transfer": .keyword, "id": .builtin, "Class": .builtin, "Nil": .builtin
        ]),
        HighlightingCase("for (NSString *item in items) { if (@available(iOS 17, *)) use(item); }", [
            "in": .keyword, "items": .identifier, "@available": .keyword, "use": .function
        ])
    ])
    func declarations(_ sample: HighlightingCase) throws {
        try sample.check(.objectiveC)
    }

    @Test("Message receivers, selector components and ordinary expressions", arguments: [
        HighlightingCase("return [[NSString alloc] initWithFormat:@\"%@\", name];", [
            "NSString": .className, "alloc": .function, "initWithFormat": .function, "@\"%@\"": .string, "name": .identifier
        ]),
        HighlightingCase("[super setValue:value forKey:key];", [
            "super": .keyword, "setValue": .function, "value": .identifier, "forKey": .function, "key": .identifier
        ]),
        HighlightingCase("[self.delegate tableView:tableView cellForRowAtIndexPath:path];", [
            "self": .keyword, "delegate": .property, "tableView": .function, "cellForRowAtIndexPath": .function, "path": .identifier
        ]),
        HighlightingCase("SEL action = @selector(save:for:); SEL start = @selector(run);", [
            "SEL": .builtin, "@selector": .keyword, "save": .selector, "for": .selector, "run": .selector
        ]),
        HighlightingCase("[target performSelector:@selector(update:) withObject:[values firstObject]];", [
            "target": .identifier, "performSelector": .function, "update": .selector, "withObject": .function, "firstObject": .function
        ]),
        HighlightingCase("[dict setObject:flag ? one : two forKey:keys[index]];", [
            "setObject": .function, "flag": .identifier, "one": .identifier, "two": .identifier,
            "forKey": .function, "keys": .identifier, "index": .identifier
        ]),
        HighlightingCase("[obj log:@{key: value} options:@[first, second]];", [
            "log": .function, "key": .identifier, "value": .identifier, "options": .function, "second": .identifier
        ]),
        HighlightingCase("[obj /* receiver */\r\n réagir:café\r\n avec:thé];", [
            "/* receiver */": .comment, "réagir": .function, "café": .identifier, "avec": .function, "thé": .identifier
        ]),
        HighlightingCase("[items[index] description]; self.URL = node->URLString;", [
            "items": .identifier, "index": .identifier, "description": .function, "URL": .property, "URLString": .property
        ]),
        HighlightingCase("[self send:items[(NSInteger)offset] to:array[(int)count]];", [
            "send": .function, "offset": .identifier, "to": .function, "count": .identifier
        ]),
        HighlightingCase("[obj send /* gap */:value]; [obj refresh // comment\r\n];", [
            "send": .function, "/* gap */": .comment, "value": .identifier, "refresh": .function, "// comment": .comment
        ]),
        HighlightingCase("[obj invoke:^(id item) { [item run]; } completion:done];", [
            "invoke": .function, "item": .identifier, "run": .function, "completion": .function, "done": .identifier
        ]),
        HighlightingCase("int delta = base - (int)offset; int copy = array[i + count];", [
            "offset": .identifier, "copy": .identifier, "i": .identifier, "count": .identifier
        ]),
        HighlightingCase("[obj send:value; int in = 0; label: return;", [
            "send": .function, "value": .identifier, "in": .identifier, "label": .identifier, "return": .keyword
        ])
    ])
    func messages(_ sample: HighlightingCase) throws {
        try sample.check(.objectiveC)
    }

    @Test("A property modifier, method and local can share a spelling")
    func mixedRoles() throws {
        let sample = HighlightingCase("@property (copy) id name; - (id)copy { id copy = [self copy]; return copy; }", [:])
        let result = try sample.highlighted(.objectiveC)
        let kinds = result.tokens.filter { sample.source[$0.range] == "copy" }.map(\.kind)
        #expect(kinds == [.attribute, .function, .identifier, .function, .identifier])
    }

    @Test("Boxed forms retain their prefix, escapes and exact literal boundaries", arguments: [
        HighlightingCase("@[@YES, @NO, @true, @false, YES, NO]", [
            "@YES": .boolean, "@NO": .boolean, "@true": .boolean, "@false": .boolean, "YES": .boolean, "NO": .boolean
        ]),
        HighlightingCase("@[@42, @-3.25f, @+5, @.5, @0xFFULL, @1e-6]", [
            "@42": .number, "@-3.25f": .number, "@+5": .number, "@.5": .number, "@0xFFULL": .number, "@1e-6": .number
        ]),
        HighlightingCase(#"@[@'a', @'\n', @'\'', L'Z', @(value + 1)]"#, [
            "@'a'": .string, #"@'\n'"#: .string, #"@'\''"#: .string, "L'Z'": .string, "value": .identifier, "1": .number
        ]),
        HighlightingCase(#"@"café \"//\" /* ... */" @"next" // @YES"#, [
            #"@"café \"//\" /* ... */""#: .string, #"@"next""#: .string, "// @YES": .comment
        ]),
        HighlightingCase("@\"broken\r\nreturn @NO;", ["@\"broken": .string, "return": .keyword, "@NO": .boolean]),
        HighlightingCase("@YESCount + @42suffix; @-foo; @", [
            "@YESCount": .attribute, "@42": .number, "suffix": .identifier, "-": .operator, "foo": .identifier
        ])
    ])
    func literals(_ sample: HighlightingCase) throws {
        try sample.check(.objectiveC)
    }
}
