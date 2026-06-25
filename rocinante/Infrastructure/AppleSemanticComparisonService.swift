//
//  AppleSemanticComparisonService.swift
//  rocinante
//
//  Concrete implementation of `SemanticComparisonService` backed by
//  `NLEmbedding.sentenceEmbedding(for:)`. Computes raw cosine similarity
//  in [-1.0, 1.0] from the sentence vectors.
//

import Foundation
import NaturalLanguage

public struct AppleSemanticComparisonService: SemanticComparisonService {

    public init() {}

    public func similarity(
        between expected: String,
        and spoken: String,
        language: String
    ) async throws -> Double {
        let trimmedExpected = expected.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSpoken = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedExpected.isEmpty, !trimmedSpoken.isEmpty else {
            throw SemanticComparisonError.emptyText
        }

        let nlLanguage = Self.nlLanguage(from: language)

        guard let embedding = NLEmbedding.sentenceEmbedding(for: nlLanguage) else {
            // The on-device sentence embedding model for this language is not
            // installed or not available on this device.
            throw SemanticComparisonError.embeddingUnavailable
        }

        guard let vExpected = embedding.vector(for: trimmedExpected),
              let vSpoken = embedding.vector(for: trimmedSpoken) else {
            throw SemanticComparisonError.embeddingUnavailable
        }

        return Self.cosineSimilarity(vExpected, vSpoken)
    }

    // MARK: - Helpers

    /// Maps a BCP-47 language tag (e.g. "es-ES") to an `NLLanguage`.
    /// Uses only the primary subtag — the regional variant doesn't affect
    /// the embedding model selection.
    private static func nlLanguage(from bcp47: String) -> NLLanguage {
        let primary = bcp47.split(separator: "-").first.map(String.init)?.lowercased() ?? bcp47.lowercased()
        return NLLanguage(rawValue: primary)
    }

    /// Cosine similarity between two equally-sized vectors. Returns a value
    /// in [-1.0, 1.0]; returns 0 when either vector is zero-magnitude or
    /// the dimensions don't match (defensive — NLEmbedding guarantees matching dims).
    private static func cosineSimilarity(_ a: [Double], _ b: [Double]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot = 0.0
        var sqA = 0.0
        var sqB = 0.0
        for i in 0..<a.count {
            dot += a[i] * b[i]
            sqA += a[i] * a[i]
            sqB += b[i] * b[i]
        }
        let denom = sqrt(sqA) * sqrt(sqB)
        guard denom > 0 else { return 0 }
        return dot / denom
    }
}
