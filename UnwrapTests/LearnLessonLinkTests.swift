//
//  LearnLessonLinkTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

@Suite("Learn lesson links")
struct LearnLessonLinkTests {
    private let lesson = LearnRoute.study("Where now?")

    @Test("Opening a link in a lesson keeps the lesson open underneath the web page")
    func linkKeepsLesson() throws {
        let url = try #require(URL(string: "https://www.hackingwithswift.com/read"))
        var navigation = LearnNavigation()
        navigation.select(lesson)
        navigation.openWebPage(url)

        #expect(navigation.selection == lesson)
        #expect(navigation.lesson?.id == "where-now")
        #expect(navigation.detailPath == [.web(url)])
    }

    @Test("Selecting the lesson that is already open keeps its web page")
    func sameSelectionKeepsWebPage() throws {
        let url = try #require(URL(string: "https://www.hackingwithswift.com/read"))
        var navigation = LearnNavigation()
        navigation.select(lesson)
        navigation.openWebPage(url)
        navigation.select(lesson)

        #expect(navigation.lesson?.id == "where-now")
        #expect(navigation.detailPath == [.web(url)])
    }

    @Test("Choosing something else in the catalog closes any open web page", arguments: [
        LearnRoute.study("Variables"),
        .glossary,
        nil
    ])
    func otherSelectionClosesWebPage(route: LearnRoute?) throws {
        let url = try #require(URL(string: "https://www.hackingwithswift.com/read"))
        var navigation = LearnNavigation()
        navigation.select(lesson)
        navigation.openWebPage(url)
        navigation.select(route)

        #expect(navigation.selection == route)
        #expect(navigation.detailPath.isEmpty)

        if case .study(let title) = route {
            #expect(navigation.lesson?.title == title)
        } else {
            #expect(navigation.lesson == nil)
        }
    }
}
