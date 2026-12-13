//
//  CFamilyAttributes.swift
//  Unwrap
//

/// C23 and C++ share [[attribute]] lists. Their arguments contain ordinary expressions.
nonisolated struct CFamilyAttributes {
    private var argumentDepth: Int?

    var isAttribute: Bool { argumentDepth == 0 }

    mutating func observe(_ context: GenericNativeScanner.Context) {
        switch context.source[context.index] {
        case "[" where argumentDepth == nil && context.source[context.index...].hasPrefix("[["):
            argumentDepth = 0
        case "(":
            argumentDepth? += 1
        case ")":
            argumentDepth? -= 1
        case "]" where argumentDepth == 0, ";", "{", "}":
            argumentDepth = nil
        default:
            break
        }
    }
}
