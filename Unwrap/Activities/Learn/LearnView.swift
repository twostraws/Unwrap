//
//  LearnView.swift
//  Unwrap
//

import SwiftUI

struct LearnView: View {
    @Environment(User.self) private var user
    @State private var navigation = LearnNavigation()

    var body: some View {
        NavigationSplitView {
            LearnCatalogView(
                chapters: Unwrap.chapters,
                user: user,
                selection: selection
            )
        } detail: {
            // Links in a lesson push a web page, so going back returns to the lesson.
            NavigationStack(path: $navigation.detailPath) {
                LearnDestinationView(
                    user: user,
                    selection: selection,
                    lesson: navigation.lesson,
                    openBrowser: openWebPage
                )
                .navigationDestination(for: LearnDetailRoute.self) { route in
                    switch route {
                    case .web(let url):
                        BrowserView(url: url)
                    }
                }
            }
        }
    }

    private var selection: Binding<LearnRoute?> {
        Binding(
            get: { navigation.selection },
            set: { navigation.select($0) }
        )
    }

    private func openWebPage(_ url: URL) {
        navigation.openWebPage(url)
    }
}
