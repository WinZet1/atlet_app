import Foundation
import UIKit

enum FoodCloudClient {
    private struct Suggestion: Codable {
        let dishName: String
        let alternatives: [String]
    }

    private struct Payload: Encodable {
        let consentGranted = true
        let mimeType = "image/jpeg"
        let imageBase64: String
        let totalGrams: Double
        let localHypothesis: Suggestion?
    }

    private struct Response: Decodable {
        struct Ingredient: Decodable {
            let nameRu: String
            let matchedFoodId: String?
            let canonicalFoodIdHint: String?
            let grams: Double?
            let estimatedSharePercent: Double?
        }
        let dishName: String
        let ingredients: [Ingredient]
        let clarifyingQuestions: [String]?
        let isBlurryOrUnreadable: Bool?
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    static func endpoint(_ address: String) -> URL? {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return nil }
        if url.path.hasSuffix("/api/food/analyze-photo") { return url }
        return url.appendingPathComponent("api/food/analyze-photo")
    }

    static func verify(image: UIImage, local: FoodAnalysisResult, catalog: FoodCatalog,
                       endpoint: URL, apiToken: String?) async throws -> FoodAnalysisResult {
        // Rendering into a fresh buffer strips EXIF/GPS and bounds the JPEG sent for verification.
        let scale = min(1, 1152 / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        let suggestion = local.components.isEmpty ? nil : Suggestion(
            dishName: local.dishTitle, alternatives: local.suggestedIDs.dropFirst().compactMap { catalog.dishes[$0]?.nameRu }
        )
        let payload = Payload(imageBase64: jpeg.base64EncodedString(), totalGrams: local.totalGrams, localHypothesis: suggestion)
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 22)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiToken, !apiToken.isEmpty {
            request.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(payload)
        try Task.checkCancellation()
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request, delegate: NoRedirects())
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try decode(data, local: local, catalog: catalog)
    }

    static func decode(_ data: Data, local: FoodAnalysisResult, catalog: FoodCatalog) throws -> FoodAnalysisResult {
        guard data.count <= 256_000 else { throw URLError(.dataLengthExceedsMaximum) }
        let reply = try JSONDecoder().decode(Response.self, from: data)
        let name = reply.dishName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, reply.isBlurryOrUnreadable != true, (1...24).contains(reply.ingredients.count) else {
            throw URLError(.cannotParseResponse)
        }
        let weightsAreGrams = reply.ingredients.allSatisfy { $0.grams != nil }
        var components = [RecognizedFoodComponent]()
        for item in reply.ingredients {
            guard let amount = weightsAreGrams ? item.grams : item.estimatedSharePercent,
                  amount.isFinite, amount > 0, amount <= 10_000,
                  let food = item.matchedFoodId.flatMap({ catalog.products[$0] })
                    ?? item.canonicalFoodIdHint.flatMap({ catalog.products[$0] })
                    ?? catalog.lookup(item.nameRu) else {
                // Never make up a missing ingredient or silently attribute its weight to the others.
                throw URLError(.cannotParseResponse)
            }
            components.append(food.component(grams: amount))
        }
        var result = local
        result.components = FoodVisionEngine.rescale(components, to: local.totalGrams)
        guard result.canLog else { throw URLError(.cannotParseResponse) }
        result.dishTitle = String(name.prefix(100))
        result.modeUsed = .hybrid
        result.clarifyingQuestions = (reply.clarifyingQuestions ?? []).prefix(3).map { String($0.prefix(160)) }
        result.uncertaintyNote = "Сервер предложил состав блюда. Проверьте продукты и их вес."
        return result
    }
}
