//
//  SemanticComparisonService.swift
//  rocinante
//
//  Domain port for how closely a spoken line matches the script line.
//  The shipping implementation (`WordMatchComparisonService`) compares
//  words in order; an embedding-based one could be added later.
//  Keeping this contract free of Apple types lets the domain be tested
//  with deterministic doubles.
//

import Foundation

public enum SemanticComparisonError: Error, Sendable {
    case emptyText
}

public protocol SemanticComparisonService: Sendable {
    /// Returns how closely `spoken` matches `expected`, where 1.0 is a perfect
    /// match and 0.0 no match at all (implementations may go below 0).
    /// The decision of "is this close enough?" (threshold) belongs to the use
    /// case, not to this service — this only measures.
    func similarity(between expected: String, and spoken: String, language: String) async throws -> Double
}
