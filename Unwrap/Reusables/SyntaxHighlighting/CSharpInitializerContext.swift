//
//  CSharpInitializerContext.swift
//  Unwrap
//

/// A comma may separate local declarations, call arguments or initializer
/// members. Only the last case makes the following assignment a property.
nonisolated struct CSharpInitializerContext {
    private var groups = [(isInitializer: Bool, pendingNew: Bool)]()
    private var pendingNew = false

    mutating func observe(_ context: GenericNativeScanner.Context) {
        if context.declarationKeyword == "new" { pendingNew = true }
        switch context.source[context.index] {
        case "(", "[":
            // A method can use the 'new' modifier to hide an inherited method.
            if context.previous?.kind == .function { pendingNew = false }
            openArguments()
        case "{":
            let nested = groups.last?.isInitializer == true && context.previousText == "=" && context.separator == nil
            let object = pendingNew && context.separator != "]"
            groups.append((object || context.declarationKeyword == "with" || nested, false))
            pendingNew = false
        case ")", "]", "}":
            pendingNew = groups.popLast()?.pendingNew ?? false
        case ";", "=":
            pendingNew = false
        default:
            break
        }
    }

    // Suspend the outer constructor while scanning its arguments or a subscript.
    mutating func openArguments() {
        groups.append((false, pendingNew))
        pendingNew = false
    }

    func startsMember(_ context: GenericNativeScanner.Context) -> Bool {
        groups.last?.isInitializer == true && (context.separator == "{" || context.separator == ",")
    }
}
