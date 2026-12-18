//
//  WebSessionClient.swift
//  ClaudeMeter
//
//  Performs claude.ai API requests from inside an invisible WKWebView.
//
//  Why: since December 2026 Cloudflare answers every plain URLSession request
//  to claude.ai/api with a "Just a moment..." challenge (HTTP 403,
//  `cf-mitigated: challenge`), whatever headers are sent. A real WebKit
//  engine passes that check, so requests are issued with `fetch()` from a
//  page loaded on the claude.ai origin.
//

import Foundation
import WebKit
import os

/// One invisible web view with its own, in-memory cookie store.
/// Each account gets its own instance, so sessions never mix.
@MainActor
final class WebSessionClient: NSObject, WKNavigationDelegate {
    private static let logger = Logger(subsystem: "com.claudemeter", category: "WebSessionClient")

    /// Lightweight page on the claude.ai origin: gives `fetch()` a same-origin context
    /// and lets WebKit pass the Cloudflare check.
    private static let bootstrapURL = URL(string: "https://claude.ai/robots.txt")!
    private static let navigationTimeout: Duration = .seconds(30)

    private var webView: WKWebView?
    private var isPageReady = false
    private var bootstrapTask: Task<Void, Error>?
    private var navigationContinuation: CheckedContinuation<Void, Error>?

    nonisolated override init() {
        super.init()
    }

    /// Perform an HTTP request with the given session key as the `sessionKey` cookie
    func fetch(url: URL, method: String, sessionKey: String, timeout: TimeInterval) async throws -> WebResponse {
        let webView = makeWebViewIfNeeded()
        try await setSessionCookie(sessionKey, in: webView)

        var response = try await performFetch(url: url, method: method, timeout: timeout, in: webView)

        // Cloudflare clearance expired: reload the bootstrap page once and retry
        if Self.isCloudflareChallenge(response) {
            Self.logger.warning("Cloudflare challenge received, reloading web session")
            isPageReady = false
            response = try await performFetch(url: url, method: method, timeout: timeout, in: webView)
        }

        return response
    }

    /// True when the response is Cloudflare's bot challenge rather than an API answer
    nonisolated static func isCloudflareChallenge(_ response: WebResponse) -> Bool {
        if response.cloudflareMitigation?.lowercased() == "challenge" { return true }
        return response.statusCode == 403 && response.body.contains("<title>Just a moment...</title>")
    }

    // MARK: - Private

    private func makeWebViewIfNeeded() -> WKWebView {
        if let webView { return webView }
        let configuration = WKWebViewConfiguration()
        // In-memory store: the session key is never written to disk by WebKit
        configuration.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 300), configuration: configuration)
        webView.navigationDelegate = self
        self.webView = webView
        return webView
    }

    private func setSessionCookie(_ sessionKey: String, in webView: WKWebView) async throws {
        guard let cookie = HTTPCookie(properties: [
            .domain: ".claude.ai",
            .path: "/",
            .name: "sessionKey",
            .value: sessionKey,
            .secure: "TRUE"
        ]) else {
            throw WebSessionError.invalidResult
        }
        await webView.configuration.websiteDataStore.httpCookieStore.setCookie(cookie)
    }

    private func performFetch(url: URL, method: String, timeout: TimeInterval, in webView: WKWebView) async throws -> WebResponse {
        try await ensurePageReady(in: webView)

        let script = """
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), timeoutMs);
        try {
            const response = await fetch(url, {
                method: method,
                credentials: 'include',
                headers: { 'Accept': 'application/json' },
                signal: controller.signal
            });
            const body = await response.text();
            return { status: response.status, body: body, mitigated: response.headers.get('cf-mitigated') || '' };
        } catch (error) {
            return { status: 0, body: '', error: error && error.name === 'AbortError' ? 'timeout' : String(error) };
        } finally {
            clearTimeout(timer);
        }
        """

        let raw = try await webView.callAsyncJavaScript(
            script,
            arguments: ["url": url.absoluteString, "method": method, "timeoutMs": Int(timeout * 1000)],
            contentWorld: .defaultClient
        )

        guard let result = raw as? [String: Any],
              let status = (result["status"] as? NSNumber)?.intValue else {
            throw WebSessionError.invalidResult
        }

        if status == 0 {
            let error = result["error"] as? String ?? "unknown"
            Self.logger.warning("fetch failed inside web view: \(error, privacy: .public)")
            // Page may be broken (e.g. web content process restarted): reload next time
            isPageReady = false
            throw URLError(error == "timeout" ? .timedOut : .networkConnectionLost)
        }

        let mitigated = result["mitigated"] as? String
        return WebResponse(
            statusCode: status,
            body: result["body"] as? String ?? "",
            cloudflareMitigation: (mitigated?.isEmpty ?? true) ? nil : mitigated
        )
    }

    private func ensurePageReady(in webView: WKWebView) async throws {
        if isPageReady { return }

        if let bootstrapTask {
            try await bootstrapTask.value
            return
        }

        let task = Task { @MainActor in
            try await self.loadBootstrapPage(in: webView)
        }
        bootstrapTask = task
        defer { bootstrapTask = nil }

        try await task.value
        isPageReady = true
    }

    private func loadBootstrapPage(in webView: WKWebView) async throws {
        let timeoutTask = Task { @MainActor in
            try await Task.sleep(for: Self.navigationTimeout)
            self.finishNavigation(with: URLError(.timedOut))
        }
        defer { timeoutTask.cancel() }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            navigationContinuation = continuation
            webView.load(URLRequest(url: Self.bootstrapURL))
        }
    }

    private func finishNavigation(with error: Error?) {
        guard let continuation = navigationContinuation else { return }
        navigationContinuation = nil
        if let error {
            continuation.resume(throwing: error)
        } else {
            continuation.resume()
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finishNavigation(with: nil)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        Self.logger.error("Bootstrap navigation failed: \(error.localizedDescription, privacy: .public)")
        finishNavigation(with: error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        Self.logger.error("Bootstrap navigation failed: \(error.localizedDescription, privacy: .public)")
        finishNavigation(with: error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Self.logger.warning("Web content process terminated, page will be reloaded")
        isPageReady = false
        finishNavigation(with: WebSessionError.navigationFailed)
    }
}
