//
//  NetworkServiceTests.swift
//  ClaudeMeterTests
//

import XCTest
@testable import ClaudeMeter

final class NetworkServiceTests: XCTestCase {
    func test_successfulResponse_isNotAnError() {
        let response = WebResponse(statusCode: 200, body: "[]", cloudflareMitigation: nil)
        XCTAssertNil(NetworkService.error(for: response))
    }

    func test_cloudflareChallenge_isReportedAsBotProtection() {
        let response = WebResponse(
            statusCode: 403,
            body: "<!DOCTYPE html><html><head><title>Just a moment...</title></head></html>",
            cloudflareMitigation: "challenge"
        )
        guard case .blockedByBotProtection = NetworkService.error(for: response) else {
            return XCTFail("Expected blockedByBotProtection")
        }
    }

    func test_invalidSession403_isReportedAsAuthenticationFailure() {
        let body = #"{"error":{"details":{"error_code":"account_session_invalid","error_visibility":"user_facing"},"message":"Invalid authorization","type":"permission_error"}}"#
        let response = WebResponse(statusCode: 403, body: body, cloudflareMitigation: nil)
        guard case .authenticationFailed = NetworkService.error(for: response) else {
            return XCTFail("Expected authenticationFailed")
        }
    }

    func test_unauthorized401_isReportedAsAuthenticationFailure() {
        let response = WebResponse(statusCode: 401, body: "", cloudflareMitigation: nil)
        guard case .authenticationFailed = NetworkService.error(for: response) else {
            return XCTFail("Expected authenticationFailed")
        }
    }

    func test_other403_isReportedAsHTTPError() {
        let response = WebResponse(statusCode: 403, body: #"{"error":{"type":"forbidden"}}"#, cloudflareMitigation: nil)
        guard case .httpError(let code) = NetworkService.error(for: response) else {
            return XCTFail("Expected httpError")
        }
        XCTAssertEqual(code, 403)
    }
}
