//
//  WebResponse.swift
//  ClaudeMeter
//

import Foundation

/// Raw HTTP result of a request performed inside the web session
struct WebResponse: Sendable {
    let statusCode: Int
    let body: String
    /// Value of the `cf-mitigated` header, when Cloudflare intercepted the request
    let cloudflareMitigation: String?
}
