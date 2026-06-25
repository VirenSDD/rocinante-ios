//
//  SemanticComparisonService.swift
//  rocinante
//
//  Domain port for semantic similarity between two texts.
//  Reference implementation uses `NLEmbedding` and cosine similarity.
//  Keeping this contract free of Apple types lets the domain be tested
//  with deterministic doubles.
//

import Foundation

public enum SemanticComparisonError: Error, Sendable {
    case unsupportedLanguage(String)
    case embeddingUnavailable
    case emptyText
}

public protocol SemanticComparisonService: Sendable {
    /// Returns the cosine similarity in [-1.0, 1.0] between the two texts:
    ///   -  1.0 = semantically identical.
    ///   -  0.0 = no semantic relation.
    ///   - -1.0 = semantically opposite (rare with sentence embeddings).
    /// The decision of "is this close enough?" (threshold) belongs to the use
    /// case, not to this service — this only measures.
    func similarity(between expected: String, and spoken: String, language: String) async throws -> Double
}
