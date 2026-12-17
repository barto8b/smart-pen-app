import Foundation

struct ClaudeError: LocalizedError {
    let errorDescription: String?
}

enum Claude {
    static func ask(jpeg: Data, prompt: String, apiKey: String) async throws -> String {
        guard !apiKey.isEmpty else { throw ClaudeError(errorDescription: "Wpisz klucz Claude API.") }

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": "claude-haiku-5-5",
            "max_tokens": 1024,
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "image",
                     "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]],
                    ["type": "text", "text": prompt],
                ],
            ]],
        ] as [String: Any])

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let message = (json?["error"] as? [String: Any])?["message"] as? String {
            throw ClaudeError(errorDescription: message)
        }
        let blocks = json?["content"] as? [[String: Any]] ?? []
        let text = blocks.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw ClaudeError(errorDescription: "Pusta odpowiedź z Claude API.") }
        return text
    }
}
