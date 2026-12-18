import CoreGraphics
import Foundation

struct AnatomyNeutralLayer {
    let path: CGPath
    let role: String
}

struct AnatomyMuscleShape {
    let path: CGPath
    let clipPolygon: CGPath?
}

struct AnatomySideAtlas {
    let viewBox: CGRect
    let outlinePath: CGPath
    let neutralLayers: [AnatomyNeutralLayer]
    let muscles: [MuscleGroup: [AnatomyMuscleShape]]
}

private struct RawNeutralItem: Codable {
    let d: String
    let role: String
}

private struct RawMuscleItem: Codable {
    let d: String
    let clipPoly: String?
}

private struct RawSideItem: Codable {
    let viewBox: String
    let outline: String
    let neutral: [RawNeutralItem]
    let muscles: [String: [RawMuscleItem]]
}

private struct RawGenderItem: Codable {
    let front: RawSideItem
    let back: RawSideItem
}

private struct RawAnatomyAtlas: Codable {
    let male: RawGenderItem
    let female: RawGenderItem
}

final class AnatomyAtlasLoader: @unchecked Sendable {
    static let shared = AnatomyAtlasLoader()

    private var cachedSides: [String: AnatomySideAtlas] = [:]
    private let lock = NSLock()

    private init() {}

    func atlas(gender: GenderOption, isBack: Bool, bundle: Bundle = .main) -> AnatomySideAtlas? {
        let genderKey = (gender == .female) ? "female" : "male"
        let sideKey = isBack ? "back" : "front"
        let cacheKey = "\(genderKey).\(sideKey)"

        lock.lock()
        if let existing = cachedSides[cacheKey] {
            lock.unlock()
            return existing
        }
        lock.unlock()

        loadAllIfNeeded(bundle: bundle)

        lock.lock()
        let result = cachedSides[cacheKey]
        lock.unlock()
        return result
    }

    private func loadAllIfNeeded(bundle: Bundle) {
        let url = bundle.url(forResource: "anatomy_atlas", withExtension: "json", subdirectory: "SeedData")
            ?? bundle.url(forResource: "anatomy_atlas", withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(RawAnatomyAtlas.self, from: data) else {
            return
        }

        let entries: [(String, RawSideItem)] = [
            ("male.front", raw.male.front),
            ("male.back", raw.male.back),
            ("female.front", raw.female.front),
            ("female.back", raw.female.back)
        ]

        var built: [String: AnatomySideAtlas] = [:]
        for (key, rawSide) in entries {
            let vb = SVGPathParser.parseViewBox(rawSide.viewBox)
            let outline = SVGPathParser.parse(rawSide.outline)
            let neutral = rawSide.neutral.map {
                AnatomyNeutralLayer(path: SVGPathParser.parse($0.d), role: $0.role)
            }
            var muscleDict: [MuscleGroup: [AnatomyMuscleShape]] = [:]
            for (muscleKey, items) in rawSide.muscles {
                guard let mg = MuscleGroup(rawValue: muscleKey) else { continue }
                muscleDict[mg] = items.map { item in
                    AnatomyMuscleShape(
                        path: SVGPathParser.parse(item.d),
                        clipPolygon: item.clipPoly.flatMap { SVGPathParser.parseClipPolygon($0) }
                    )
                }
            }
            built[key] = AnatomySideAtlas(
                viewBox: vb,
                outlinePath: outline,
                neutralLayers: neutral,
                muscles: muscleDict
            )
        }

        lock.lock()
        cachedSides = built
        lock.unlock()
    }
}
