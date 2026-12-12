//
//  StreakRegressionTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

extension UserCoreTests {
    @Test("Opening Home on five consecutive days builds a streak without earning points")
    func homeOnlyLaunches() throws {
        try withEmptyProfile {
            let calendar = Calendar.current
            let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 12)))
            for day in 0..<5 {
                let now = try #require(calendar.date(byAdding: .day, value: day, to: start))
                let user = User.forLaunch(at: now)
                #expect(user.streakDays == day + 1)
                #expect(user.bestStreak == day + 1)
                #expect(user.totalPoints == 0)
                #expect(User.load(testMode: true) == nil)
            }
        }
    }

    @Test("A streak stays local across midnight and moves into the first saved profile")
    func firstSaveAfterHomeVisits() throws {
        try withEmptyProfile {
            let now = Date(timeIntervalSince1970: 1_790_000_000)
            let tomorrow = try #require(Calendar.current.date(byAdding: .day, value: 1, to: now))
            let user = User.forLaunch(at: now)
            user.reconcileStreak(at: tomorrow)
            #expect(User.load() == nil)
            let nextVisit = User.forLaunch(at: tomorrow)
            #expect(nextVisit.streakDays == 2)

            nextVisit.learnedSection("variables")
            let saved = try #require(User.load())
            #expect(saved.streakDays == 2)
            #expect(saved.hasLearned("variables"))
            #expect(UserDefaults.standard.object(forKey: User.testStreakKey) == nil)
        }
    }

    @Test("An incoming profile replaces the local first visit and resumes normal streak saves")
    func incomingProgressAfterLaunch() throws {
        try withEmptyProfile {
            let now = Date(timeIntervalSince1970: 1_790_000_000)
            let yesterday = try #require(Calendar.current.date(byAdding: .day, value: -1, to: now))
            let user = User.forLaunch(at: now)
            let incoming = User(now: yesterday)
            incoming.streakDays = 7
            incoming.bestStreak = 12
            incoming.practicePoints = 90
            user.replaceProgress(with: incoming)
            user.reconcileStreak(at: now)

            let saved = try #require(User.load())
            #expect(saved.streakDays == 8)
            #expect(saved.bestStreak == 12)
            #expect(saved.practicePoints == 90)
            #expect(UserDefaults.standard.object(forKey: User.testStreakKey) == nil)
        }
    }

    @Test("A midnight daylight saving transition still counts as one day")
    func missingMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        let first = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 6, hour: 12)))
        let next = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 7, hour: 12)))
        #expect(first.days(between: next, calendar: calendar) == 1)
        #expect(next.days(between: first, calendar: calendar) == 1)
    }

    private func withEmptyProfile(_ test: () throws -> Void) throws {
        try #require(User.isRunningTests)
        let defaults = UserDefaults.standard
        let profile = defaults.data(forKey: User.testUserKey)
        let streak = defaults.data(forKey: User.testStreakKey)
        defer {
            defaults.set(profile, forKey: User.testUserKey)
            defaults.set(streak, forKey: User.testStreakKey)
        }
        User.destroyTestUser()
        try test()
    }
}
