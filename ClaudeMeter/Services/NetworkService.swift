//
//  NetworkService.swift
//  ClaudeMeter
//
//  Created by Edd on 2025-11-14.
//

import Foundation
import os

/// Actor-isolated network service.
///
/// Requests are executed by `WebSessionClient` inside an invisible WKWebView:
/// since December 2026 Cloudflare blocks plain URLSession requests to claude.ai
/// with a 403 challenge, while a real WebKit engine passes it.
actor NetworkService: NetworkServiceProtocol {
    private static let logger = Logger(subsystem: "com.claudemeter", category: "NetworkService")
    private static let requestTimeout: TimeInterval = 30
    private let client: WebSessionClient

    init(client: WebSessionClient = WebSessionClient()) {
        self.client = client
    }

    /// Perform a generic HTTP request
    func request<T: Decodable>(
        _ endpoint: String,
        method: HTTPMethod = .get,
        sessionKey: String
    ) async throws -> T {
        // Validate HTTPS
        guard endpoint.hasPrefix("https://") else {
            throw NetworkError.invalidURL
        }

        guard let url = URL(string: endpoint) else {
            throw NetworkError.invalidURL
        }

        let response = try await client.fetch(
            url: url,
            method: method.rawValue,
            sessionKey: sessionKey,
            timeout: Self.requestTimeout
        )

        if let error = Self.error(for: response) {
            Self.logger.error("HTTP \(response.statusCode) from \(endpoint): \(String(response.body.prefix(500)))")
            throw error
        }

        // Decode response
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(T.self, from: Data(response.body.utf8))
        } catch {
            Self.logger.error("Failed to decode response from \(endpoint): \(error.localizedDescription)\nResponse: \(String(response.body.prefix(500)))")
            throw NetworkError.decodingFailed(underlyingError: error)
        }
    }

    /// Map an HTTP response to the error it represents, or nil on success
    static func error(for response: WebResponse) -> NetworkError? {
        let status = response.statusCode
        if (200...299).contains(status) { return nil }

        if WebSessionClient.isCloudflareChallenge(response) {
            return .blockedByBotProtection
        }
        if status == 401 {
            return .authenticationFailed
        }
        // claude.ai now answers an invalid or expired session with 403
        // `permission_error` / `account_session_invalid` instead of 401
        if status == 403 && response.body.contains("account_session_invalid") {
            return .authenticationFailed
        }
        if status == 429 {
            return .rateLimitExceeded
        }
        return .httpError(statusCode: status)
    }
}
