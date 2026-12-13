//
//  BashGroup.swift
//  Unwrap
//

/// A nested command can have its own heredocs before the enclosing command finishes.
nonisolated struct BashGroup {
    let closing: String
    let context: BashWordContext
    let quoted: Bool
    let depth: Int
    let documents: [BashHereDocument]
}
