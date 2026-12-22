//
//  TapToCodeContent.swift
//  Unwrap
//

import Foundation

struct TapToCodeContent: Decodable, Equatable {
    let question: String
    let existingCode: String
    let components: [String]

    /// Other orders that answer the question just as well, each listing positions in `components`.
    let alternativeOrders: [[Int]]?

    /// The alternative orders written out using a question's resolved components.
    func alternativeSolutions(for components: [String]) throws -> [[String]] {
        try (alternativeOrders ?? []).map { order in
            // An alternative rearranges the same code, so it must use every component exactly once.
            guard order.sorted() == Array(components.indices) else {
                throw PracticeContentError.invalidContent("TapToCode.json")
            }

            return order.map { components[$0] }
        }
    }
}
