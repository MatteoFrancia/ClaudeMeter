//
//  WebSessionError.swift
//  ClaudeMeter
//

import Foundation

/// Errors raised by the web session itself (not by the HTTP response)
enum WebSessionError: Error {
    case navigationFailed
    case invalidResult
}
