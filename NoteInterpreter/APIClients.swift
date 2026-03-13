//
//  APIClients.swift
//  NoteInterpreter
//
//  OpenAI + Anthropic API clients using URLSession + async/await.
//  No external dependencies.
//

import Foundation

// MARK: - Shared models

struct ChatMessage: Codable {
    let role: String   // "system", "user", "assistant"
    let content: String
}

enum APIError: LocalizedError {
    case httpError(status: Int, body: String)
    case noContent

    var errorDescription: String? {
        switch self {
        case .httpError(let status, let body):
            return "HTTP \(status): \(body)"
        case .noContent:
            return "No content in response"
        }
    }
}

// MARK: - OpenAI

struct OpenAIChatRequest: Encodable {
    let model: String
    let messages: [ChatMessage]
    let max_tokens: Int?
}

struct OpenAIChatResponse: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: ChatMessage
    }
}

struct OpenAIClient {
    let apiKey: String

    func chat(
        messages: [ChatMessage],
        model: String = "gpt-4o-mini",
        maxTokens: Int = 1024
    ) async throws -> String {
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = OpenAIChatRequest(
            model: model,
            messages: messages,
            max_tokens: maxTokens
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let http = response as? HTTPURLResponse
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown"
            throw APIError.httpError(status: http?.statusCode ?? 0, body: errorBody)
        }

        let chatResponse = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)

        guard let text = chatResponse.choices.first?.message.content else {
            throw APIError.noContent
        }

        return text
    }
}

// MARK: - Anthropic

struct AnthropicRequest: Encodable {
    let model: String
    let max_tokens: Int
    let system: String?       // top-level, NOT in messages
    let messages: [ChatMessage]
}

struct AnthropicResponse: Decodable {
    let content: [ContentBlock]

    struct ContentBlock: Decodable {
        let type: String
        let text: String
    }
}

struct AnthropicClient {
    let apiKey: String

    func chat(
        messages: [ChatMessage],
        system: String? = nil,
        model: String = "claude-sonnet-4-20250514",
        maxTokens: Int = 1024
    ) async throws -> String {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = AnthropicRequest(
            model: model,
            max_tokens: maxTokens,
            system: system,
            messages: messages
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let http = response as? HTTPURLResponse
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown"
            throw APIError.httpError(status: http?.statusCode ?? 0, body: errorBody)
        }

        let anthropicResponse = try JSONDecoder().decode(AnthropicResponse.self, from: data)

        guard let text = anthropicResponse.content.first?.text else {
            throw APIError.noContent
        }

        return text
    }
}
