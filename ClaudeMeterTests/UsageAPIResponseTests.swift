//
//  UsageAPIResponseTests.swift
//  ClaudeMeterTests
//

import XCTest
@testable import ClaudeMeter

final class UsageAPIResponseTests: XCTestCase {
    func test_resetDatesWithoutFractionalSeconds_areParsed() throws {
        let json = #"""
        {"five_hour":{"utilization":8.0,"resets_at":"2026-12-17T06:20:00+00:00"},
         "seven_day":{"utilization":12.0,"resets_at":"2026-12-19T20:00:00+00:00"}}
        """#
        let response = try JSONDecoder().decode(UsageAPIResponse.self, from: Data(json.utf8))
        let usage = try response.toDomain()

        XCTAssertEqual(usage.sessionUsage.resetAt, ISO8601DateFormatter().date(from: "2026-12-17T06:20:00Z"))
        XCTAssertEqual(usage.weeklyUsage.resetAt, ISO8601DateFormatter().date(from: "2026-12-19T20:00:00Z"))
    }

    func test_resetDatesWithFractionalSeconds_areStillParsed() throws {
        let json = #"""
        {"five_hour":{"utilization":8.0,"resets_at":"2026-12-17T06:20:00.123456+00:00"},
         "seven_day":{"utilization":12.0,"resets_at":"2026-12-19T20:00:00.5+00:00"}}
        """#
        let response = try JSONDecoder().decode(UsageAPIResponse.self, from: Data(json.utf8))
        XCTAssertNoThrow(try response.toDomain())
    }

    func test_nullResetDates_fallBackToWindowLength() throws {
        let json = #"""
        {"five_hour":{"utilization":0.0,"resets_at":null},
         "seven_day":{"utilization":3.0,"resets_at":null},
         "seven_day_sonnet":{"utilization":0.0,"resets_at":null}}
        """#
        let before = Date()
        let usage = try JSONDecoder().decode(UsageAPIResponse.self, from: Data(json.utf8)).toDomain()

        XCTAssertEqual(usage.sessionUsage.resetAt.timeIntervalSince(before), 5 * 3600, accuracy: 5)
        XCTAssertEqual(usage.weeklyUsage.resetAt.timeIntervalSince(before), 7 * 24 * 3600, accuracy: 5)
        XCTAssertNotNil(usage.sonnetUsage)
    }

    func test_malformedResetDate_isRejected() throws {
        let json = #"""
        {"five_hour":{"utilization":1.0,"resets_at":"not-a-date"},
         "seven_day":{"utilization":3.0,"resets_at":"2026-12-19T20:00:00+00:00"}}
        """#
        let response = try JSONDecoder().decode(UsageAPIResponse.self, from: Data(json.utf8))
        XCTAssertThrowsError(try response.toDomain())
    }
}
