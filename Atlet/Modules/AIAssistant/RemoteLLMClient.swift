import Foundation

final class RemoteLLMClient {
    static let shared = RemoteLLMClient()
    static let apiTokenKeychainKey = "atlet.ai.backend.token"

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// Sends a query to a user-configured HTTPS backend proxy (zero secret keys are embedded in the iOS binary).
    func sendPrompt(
        query: String,
        endpointURLString: String,
        contextSummary: String?
    ) async throws -> String {
        guard let url = URL(string: endpointURLString.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https" else {
            throw URLError(.badURL)
        }

        struct Payload: Encodable {
            let message: String
            let systemGuidance: String
            let userContext: String?
        }

        struct ResponsePayload: Decodable {
            let reply: String?
            let answer: String?
        }

        let payload = Payload(
            message: query,
            systemGuidance: "Ты спортивный консультант на русском языке. Не выдумывай данные пользователя, не ставь медицинские диагнозы, не рекомендуй запрещённые препараты и не советуй тренироваться через боль.",
            userContext: contextSummary
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 18
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = KeychainStore.loadString(forKey: Self.apiTokenKeychainKey), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(ResponsePayload.self, from: data)
        if let text = decoded.reply ?? decoded.answer, !text.isEmpty {
            return text
        }
        throw URLError(.cannotParseResponse)
    }
}
