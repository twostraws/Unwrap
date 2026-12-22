//
//  LearnNavigation.swift
//  Unwrap
//

import Foundation

/// What the Learn tab is showing: the item selected in the catalog, the lesson it loads,
/// and anything opened on top of that lesson.
struct LearnNavigation {
    private(set) var selection: LearnRoute?
    private(set) var lesson: Lesson?

    /// Web pages are pushed on top of the selection, so going back returns to the lesson that linked to them.
    var detailPath = [LearnDetailRoute]()

    mutating func select(_ route: LearnRoute?) {
        // Selecting what's already open leaves it alone, along with any web page above it.
        guard route != selection else { return }

        if case .study(let title) = route {
            lesson = try? Lesson(title: title)
        } else {
            lesson = nil
        }

        selection = route
        detailPath.removeAll()
    }

    mutating func openWebPage(_ url: URL) {
        detailPath.append(.web(url))
    }
}
