import Foundation

enum OpenFoodFactsError: LocalizedError {
    case invalidURL
    case networkUnavailable
    case notFound
    case incompleteNutritionData
    case serverError

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Некорректный запрос к базе продуктов."
        case .networkUnavailable: return "Нет подключения к интернету. Вы можете выбрать локальный продукт или ввести данные с упаковки вручную."
        case .notFound: return "Продукт с таким штрихкодом не найден в Open Food Facts. Введите пищевую ценность вручную."
        case .incompleteNutritionData: return "В карточке Open Food Facts отсутствуют полные данные о КБЖУ. Проверьте и дополните значения вручную."
        case .serverError: return "Сервис Open Food Facts временно недоступен."
        }
    }
}

struct OpenFoodFactsProductResult: Identifiable {
    let id: String
    let barcode: String?
    let name: String
    let brand: String
    let kcalPer100g: Double
    let proteinPer100g: Double
    let fatPer100g: Double
    let carbsPer100g: Double
    let fiberPer100g: Double
}

final class OpenFoodFactsClient {
    static let shared = OpenFoodFactsClient()

    static let userAgent = "AtletFitnessApp/1.0 (iOS; Local-First Fitness; Contact: support@atlet-app.local)"
    static let attributionText = "Данные о продуктах по штрихкоду могут загружаться из открытой базы Open Food Facts (лицензия ODbL)."

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchProduct(barcode: String) async throws -> OpenFoodFactsProductResult {
        let cleaned = barcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(cleaned).json") else {
            throw OpenFoodFactsError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw OpenFoodFactsError.networkUnavailable
        }

        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw OpenFoodFactsError.serverError
        }

        return try Self.decodeSingleProductResponse(data: data, barcode: cleaned)
    }

    func searchProducts(query: String) async throws -> [OpenFoodFactsProductResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://world.openfoodfacts.org/cgi/search.pl?search_terms=\(encoded)&search_simple=1&action=process&json=1&page_size=20&lc=ru") else {
            throw OpenFoodFactsError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw OpenFoodFactsError.networkUnavailable
        }

        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw OpenFoodFactsError.serverError
        }

        return Self.decodeSearchResponse(data: data)
    }

    // MARK: - Pure Decoding Helpers (Directly Unit Testable)

    static func decodeSingleProductResponse(data: Data, barcode: String) throws -> OpenFoodFactsProductResult {
        struct Response: Decodable {
            let status: Int?
            let product: ProductPayload?
        }

        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard decoded.status == 1, let product = decoded.product else {
            throw OpenFoodFactsError.notFound
        }
        guard let mapped = mapPayload(product, fallbackBarcode: barcode) else {
            throw OpenFoodFactsError.incompleteNutritionData
        }
        return mapped
    }

    static func decodeSearchResponse(data: Data) -> [OpenFoodFactsProductResult] {
        struct SearchResponse: Decodable {
            let products: [ProductPayload]?
        }
        guard let decoded = try? JSONDecoder().decode(SearchResponse.self, from: data),
              let products = decoded.products else {
            return []
        }
        return products.compactMap { mapPayload($0, fallbackBarcode: $0.code) }
    }

    private struct ProductPayload: Decodable {
        let code: String?
        let product_name_ru: String?
        let product_name: String?
        let brands: String?
        let nutriments: NutrimentsPayload?
    }

    private struct NutrimentsPayload: Decodable {
        let energy_kcal_100g: Double?
        let proteins_100g: Double?
        let fat_100g: Double?
        let carbohydrates_100g: Double?
        let fiber_100g: Double?

        enum CodingKeys: String, CodingKey {
            case energy_kcal_100g = "energy-kcal_100g"
            case proteins_100g = "proteins_100g"
            case fat_100g = "fat_100g"
            case carbohydrates_100g = "carbohydrates_100g"
            case fiber_100g = "fiber_100g"
        }
    }

    private static func mapPayload(_ payload: ProductPayload, fallbackBarcode: String?) -> OpenFoodFactsProductResult? {
        let rawName = (payload.product_name_ru?.isEmpty == false ? payload.product_name_ru : payload.product_name) ?? ""
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty,
              let n = payload.nutriments,
              let kcal = n.energy_kcal_100g else {
            return nil
        }

        return OpenFoodFactsProductResult(
            id: fallbackBarcode ?? UUID().uuidString,
            barcode: fallbackBarcode,
            name: name,
            brand: payload.brands ?? "",
            kcalPer100g: max(0, kcal),
            proteinPer100g: max(0, n.proteins_100g ?? 0),
            fatPer100g: max(0, n.fat_100g ?? 0),
            carbsPer100g: max(0, n.carbohydrates_100g ?? 0),
            fiberPer100g: max(0, n.fiber_100g ?? 0)
        )
    }
}
