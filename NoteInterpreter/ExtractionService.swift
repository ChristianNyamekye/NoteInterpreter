//
//  ExtractionService.swift
//  NoteInterpreter
//
//  Sends a sentence to an LLM and parses the structured extraction result.
//  Handles compound sentences by splitting them via the LLM first.
//

import Foundation

enum ExtractionError: LocalizedError {
    case noAPIKey
    case parsingFailed
    case invalidEventType(String)

    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "No API key configured. Tap the gear icon to add one."
        case .parsingFailed:
            return "Could not parse the LLM response. Please try again."
        case .invalidEventType(let t):
            return "Unexpected event type: \(t)"
        }
    }
}

struct ExtractionService {

    // MARK: - System Prompt

    static let systemPrompt = """
    You are a structured data extraction system. Given a sentence, classify it and extract entities.

    Classification rules:
    - "object_location": someone placed, put, left, or stored an object at a location
    - "medication_intake": someone took, had, or consumed medication
    - "unknown": neither of the above applies

    Disambiguation:
    - If the sentence describes consuming or administering medication into the body, classify as "medication_intake" even if a body location is mentioned (e.g. "I placed the aspirin under my tongue" → medication_intake).
    - If the sentence describes storing or leaving an item somewhere for later retrieval, classify as "object_location" even if the item is medication (e.g. "I left my pills on the counter" → object_location).

    Extraction rules:
    - Extract ONLY exact text that appears in the original sentence. No inference or paraphrasing.
    - Fields that do not apply MUST be null.
    - object: the physical item mentioned (for object_location only)
    - location: where it was placed (for object_location only)
    - medication: the medication name or description (for medication_intake only)
    - time_expression: when it was taken (for medication_intake only)

    Respond with ONLY valid JSON matching this exact schema — no markdown, no explanation:
    {"event_type":"...","entities":{"object":...,"location":...,"medication":...,"time_expression":...}}
    """

    // MARK: - Compound Sentence Splitter Prompt

    private static let splitPrompt = """
    You are a sentence splitter. Given a sentence, determine if it contains multiple distinct events.
    - If it contains multiple events (joined by "and", "then", "also", etc.), split them into separate complete sentences, one per line.
    - If it is a single event, return it unchanged on one line.
    - Each output sentence must be a complete, standalone sentence.
    - Do NOT add any explanation, numbering, or bullets. Just the sentences, one per line.
    """

    // MARK: - Public API

    /// Extract structured data from a sentence. Handles compound sentences by splitting first.
    /// Returns an array because compound sentences produce multiple extractions.
    static func extract(
        sentence: String,
        apiKey: String,
        provider: String
    ) async throws -> [ExtractionResult] {

        guard !apiKey.trimmingCharacters(in: .whitespaces).isEmpty,
              apiKey != "API-KEY" else {
            throw ExtractionError.noAPIKey
        }

        // Step 1: Split compound sentences via LLM
        let clauses = try await splitSentence(sentence, apiKey: apiKey, provider: provider)

        // Step 2: Extract each clause independently
        var results: [ExtractionResult] = []
        for clause in clauses {
            let result = try await extractSingle(
                sentence: clause,
                apiKey: apiKey,
                provider: provider
            )
            results.append(result)
        }

        return results
    }

    // MARK: - Sentence Splitter

    private static func splitSentence(
        _ sentence: String,
        apiKey: String,
        provider: String
    ) async throws -> [String] {

        let rawResponse: String

        if provider == "anthropic" {
            let client = AnthropicClient(apiKey: apiKey)
            rawResponse = try await client.chat(
                messages: [ChatMessage(role: "user", content: sentence)],
                system: splitPrompt,
                maxTokens: 256
            )
        } else {
            let client = OpenAIClient(apiKey: apiKey)
            rawResponse = try await client.chat(
                messages: [
                    ChatMessage(role: "system", content: splitPrompt),
                    ChatMessage(role: "user", content: sentence)
                ],
                maxTokens: 256
            )
        }

        // Parse: one sentence per line, filter empty lines
        let lines = rawResponse
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // Fallback: if splitting returned nothing usable, use original
        return lines.isEmpty ? [sentence] : lines
    }

    // MARK: - Single Extraction

    private static func extractSingle(
        sentence: String,
        apiKey: String,
        provider: String
    ) async throws -> ExtractionResult {

        let rawResponse: String

        if provider == "anthropic" {
            let client = AnthropicClient(apiKey: apiKey)
            rawResponse = try await client.chat(
                messages: [ChatMessage(role: "user", content: sentence)],
                system: systemPrompt,
                maxTokens: 256
            )
        } else {
            let client = OpenAIClient(apiKey: apiKey)
            rawResponse = try await client.chat(
                messages: [
                    ChatMessage(role: "system", content: systemPrompt),
                    ChatMessage(role: "user", content: sentence)
                ],
                maxTokens: 256
            )
        }

        return try parseResult(from: rawResponse)
    }

    // MARK: - JSON Parsing

    private static func parseResult(from raw: String) throws -> ExtractionResult {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip markdown fencing
        if cleaned.hasPrefix("```") {
            if let firstNewline = cleaned.firstIndex(of: "\n") {
                cleaned = String(cleaned[cleaned.index(after: firstNewline)...])
            }
            if cleaned.hasSuffix("```") {
                cleaned = String(cleaned.dropLast(3))
            }
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let data = cleaned.data(using: .utf8) else {
            throw ExtractionError.parsingFailed
        }

        do {
            let result = try JSONDecoder().decode(ExtractionResult.self, from: data)

            let allowed = ["object_location", "medication_intake", "unknown"]
            guard allowed.contains(result.event_type) else {
                throw ExtractionError.invalidEventType(result.event_type)
            }

            return result
        } catch is ExtractionError {
            throw ExtractionError.parsingFailed
        } catch {
            throw ExtractionError.parsingFailed
        }
    }
}
