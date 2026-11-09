//
//  WordMatchComparisonService.swift
//  rocinante
//
//  `SemanticComparisonService` implementation that scores how closely the
//  spoken words match the script line, in order. No model or download needed,
//  so it behaves the same on every iOS version and device.
//
//  Replaces the earlier `NLEmbedding.sentenceEmbedding` implementation: that
//  model ships on iOS 26 but is missing on iOS 27.2 (verified on an iPhone
//  16 Pro Max), and `NLContextualEmbedding` scored even unrelated lines above
//  0.80 with mean pooling. Matching words is also what memorising a script
//  needs: the right words, not just the same meaning.
//

import Foundation

public struct WordMatchComparisonService: SemanticComparisonService {

    public init() {}

    public func similarity(
        between expected: String,
        and spoken: String,
        language: String
    ) async throws -> Double {
        let expectedWords = Self.words(expected)
        let spokenWords = Self.words(spoken)
        guard !expectedWords.isEmpty, !spokenWords.isEmpty else {
            throw SemanticComparisonError.emptyText
        }
        return Self.wordSimilarity(expectedWords, spokenWords)
    }

    /// 1 − (word-level edit distance ÷ longer line's word count), in [0, 1].
    /// With the 0.80 threshold, roughly one word in five may be wrong,
    /// missing or extra.
    static func wordSimilarity(_ expected: String, _ spoken: String) -> Double {
        wordSimilarity(words(expected), words(spoken))
    }

    // MARK: - Helpers

    /// Splits text into comparable words: lowercased, without punctuation or
    /// symbols (the recognizer never emits "¡", "¿" or commas) and with accents
    /// folded (it sometimes drops or adds tildes).
    static func words(_ text: String) -> [String] {
        let unwanted = CharacterSet.punctuationCharacters.union(.symbols)
        let stripped = String(String.UnicodeScalarView(
            text.unicodeScalars.map { unwanted.contains($0) ? " " : $0 }
        ))
        return stripped
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
    }

    private static func wordSimilarity(_ a: [String], _ b: [String]) -> Double {
        guard !a.isEmpty, !b.isEmpty else { return 0 }

        // Classic Levenshtein over words, two rolling rows.
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return 1.0 - Double(previous[b.count]) / Double(max(a.count, b.count))
    }
}
