import Accelerate
import CoreML
import Foundation
@preconcurrency import Vision

/// One CPU/GPU/Neural Engine session for the app. Actor isolation serializes concurrent
/// camera and gallery requests and keeps prediction and model loading off the UI thread.
actor FoodImageClassifier {
    static let shared = FoodImageClassifier()
    private var encoder: VNCoreMLModel?
    private var index: FoodVectorIndex?

    enum Failure: Error { case modelMissing, invalidOutput, invalidIndex }

    struct Prediction: Sendable {
        let ids: [String]
        let similarity: Float
        let margin: Float
        let isPackage: Bool
        let embedding: [Float]

        // Cosine distance and margin are ranking signals, never probabilities.
        var uncertain: Bool { similarity < 0.108 || margin < 0.006 }
    }

    func predict(_ image: CGImage, detailed: Bool = false) throws -> Prediction {
        try Task.checkCancellation()
        if index == nil { index = try FoodVectorIndex() }
        guard let index else { throw Failure.invalidIndex }
        let whole = try encode(image)
        var result = try index.rank(whole)
        try Task.checkCancellation()
        // Do not force a second ingredient by splitting every photo into halves.
        // Re-examine the centre only when the first view is ambiguous.
        if !result.isPackage, !result.ids.isEmpty,
           detailed || result.uncertain {
            let side = CGFloat(min(image.width, image.height)) * 0.94
            let rect = CGRect(x: (CGFloat(image.width) - side) / 2,
                              y: (CGFloat(image.height) - side) / 2, width: side, height: side)
            if let crop = image.cropping(to: rect.integral), let centre = try? encode(crop) {
                let blended = zip(whole, centre).map { 0.65 * $0.0 + 0.35 * $0.1 }
                let reranked = try index.rank(Self.normalized(blended))
                // Retain the full frame vector for repeat-photo matching across modes.
                result = Prediction(ids: reranked.ids, similarity: reranked.similarity,
                                    margin: reranked.margin, isPackage: reranked.isPackage, embedding: whole)
            }
        }
        return result
    }

    private func encode(_ image: CGImage) throws -> [Float] {
        if encoder == nil {
            guard let url = Bundle.main.url(forResource: "FoodEncoder", withExtension: "mlmodelc") else {
                throw Failure.modelMissing
            }
            let config = MLModelConfiguration()
            #if targetEnvironment(simulator)
            config.computeUnits = .cpuOnly
            #else
            config.computeUnits = .all
            #endif
            encoder = try VNCoreMLModel(for: MLModel(contentsOf: url, configuration: config))
        }
        guard let encoder else { throw Failure.modelMissing }
        let request = VNCoreMLRequest(model: encoder)
        request.imageCropAndScaleOption = .scaleFill
        try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])
        guard let observation = request.results?.first as? VNCoreMLFeatureValueObservation,
              let output = observation.featureValue.multiArrayValue,
              output.count == FoodVectorIndex.dimension else {
            throw Failure.invalidOutput
        }
        return try Self.normalized((0..<output.count).map { output[$0].floatValue })
    }

    private static func normalized(_ vector: [Float]) throws -> [Float] {
        let length = sqrt(vDSP.sumOfSquares(vector))
        guard length.isFinite, length > 0.0001 else { throw Failure.invalidOutput }
        return vDSP.divide(vector, length)
    }

    // Prefix prevents older archived Vision observations from being read as raw floats.
    private static let prefix = Data("ATLET-SIGLIP2-384-v1\n".utf8)

    nonisolated static func signature(_ embedding: [Float]) -> Data {
        var blob = prefix
        embedding.withUnsafeBytes { blob.append(contentsOf: $0) }
        return blob
    }

    nonisolated static func recalled(_ vector: [Float], from memory: [PersonalFoodMemoryItem]) -> PersonalFoodMemoryItem? {
        guard vector.count == FoodVectorIndex.dimension else { return nil }
        var best: PersonalFoodMemoryItem?
        var similarity: Float = 0.955
        for item in memory.prefix(80) {
            guard let blob = item.featurePrintData, blob.starts(with: prefix),
                  blob.count == prefix.count + vector.count * MemoryLayout<Float>.stride else { continue }
            var archived = [Float](repeating: 0, count: vector.count)
            _ = archived.withUnsafeMutableBytes { blob.copyBytes(to: $0, from: prefix.count..<blob.count) }
            let score = vDSP.dot(vector, archived)
            if score > similarity && score <= 1.0001 && abs(vDSP.sumOfSquares(archived) - 1) < 0.001 {
                best = item
                similarity = score
            }
        }
        return best
    }
}

struct FoodVectorIndex: Sendable {
    static let dimension = 768
    private let ids: [String]
    private let matrix: [Float]
    private let rows: Int

    private struct Metadata: Decodable {
        struct Encoder: Decodable {
            let dim: Int
            let inputSize: Int
        }
        let secondaryEncoder: Encoder
        let rows: Int
        let classIds: [String]
        let cookingProbeIds: [String]
        let specialProbeIds: [String]
    }

    init(bundle: Bundle = .main) throws {
        guard let meta = bundle.url(forResource: "food_prototypes_meta", withExtension: "json"),
              let file = bundle.url(forResource: "food_prototypes_siglip2_f16", withExtension: "bin") else {
            throw FoodImageClassifier.Failure.invalidIndex
        }
        let info = try JSONDecoder().decode(Metadata.self, from: Data(contentsOf: meta))
        let bytes = try Data(contentsOf: file, options: .mappedIfSafe)
        let classes = FoodVisionEngine.loadTaxonomy(bundle: bundle)
        guard info.secondaryEncoder.dim == Self.dimension, info.secondaryEncoder.inputSize == 384,
              info.classIds.count >= 3, info.classIds == classes.map(\.id),
              info.specialProbeIds == ["__packaged__", "__non_food__"],
              info.rows == info.classIds.count + info.cookingProbeIds.count + 2,
              bytes.count == info.rows * Self.dimension * 2 else {
            throw FoodImageClassifier.Failure.invalidIndex
        }
        ids = info.classIds
        rows = info.rows
        // vImage also supports float16 conversion on Intel iOS simulators.
        let count = bytes.count / 2
        var values = [Float](repeating: 0, count: count)
        let status = bytes.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            values.withUnsafeMutableBytes { destination in
                var source = vImage_Buffer(data: UnsafeMutableRawPointer(mutating: raw.baseAddress),
                                           height: 1, width: vImagePixelCount(count), rowBytes: count * 2)
                var output = vImage_Buffer(data: destination.baseAddress, height: 1,
                                           width: vImagePixelCount(count), rowBytes: count * 4)
                return vImageConvert_Planar16FtoPlanarF(&source, &output, 0)
            }
        }
        guard status == kvImageNoError, values.allSatisfy(\.isFinite) else {
            throw FoodImageClassifier.Failure.invalidIndex
        }
        matrix = values
    }

    func rank(_ vector: [Float]) throws -> FoodImageClassifier.Prediction {
        guard vector.count == Self.dimension, vector.allSatisfy(\.isFinite) else {
            throw FoodImageClassifier.Failure.invalidOutput
        }
        var scores = [Float](repeating: 0, count: rows)
        vDSP_mmul(matrix, 1, vector, 1, &scores, 1, vDSP_Length(rows), 1, vDSP_Length(Self.dimension))
        let order = ids.indices.sorted { scores[$0] > scores[$1] }
        let top = scores[order[0]]
        let margin = top - scores[order[1]]
        let packaged = scores[rows - 2]
        let nonFood = scores[rows - 1]
        let isPackage = packaged > 0.075 && packaged > nonFood && packaged >= top - 0.005
        let isPlausible = top >= 0.087 && top - max(packaged, nonFood) >= 0.025
        let choices = isPlausible ? order.prefix(4).map { ids[$0] } : []
        return FoodImageClassifier.Prediction(ids: choices, similarity: top, margin: margin,
                                              isPackage: isPackage, embedding: vector)
    }
}
