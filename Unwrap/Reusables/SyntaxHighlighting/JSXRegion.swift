//
//  JSXRegion.swift
//  Unwrap
//

nonisolated enum JSXRegion: Equatable {
    case openingTag
    case children
    case closingTag
    case expression(braceDepth: Int)
}
