import ImageIO
import SwiftUI
import UIKit

final class RetinaImageLoader: @unchecked Sendable {
    static let shared = RetinaImageLoader()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 64 * 1024 * 1024
        c.countLimit = 220
        return c
    }()

    private var memoryObserver: NSObjectProtocol?

    private init() {
        memoryObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.cache.removeAllObjects()
        }
    }

    deinit {
        if let memoryObserver {
            NotificationCenter.default.removeObserver(memoryObserver)
        }
    }

    static func resolveBundleURL(for relativePath: String?, bundle: Bundle = .main) -> URL? {
        guard let relativePath, !relativePath.isEmpty else { return nil }
        var cleaned = relativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("./") {
            cleaned.removeFirst(2)
        } else if cleaned.hasPrefix("/") {
            cleaned.removeFirst(1)
        }
        if cleaned.hasPrefix("media/") {
            cleaned = "Media/" + cleaned.dropFirst("media/".count)
        } else if !cleaned.hasPrefix("Media/") {
            cleaned = "Media/" + cleaned
        }

        let ns = cleaned as NSString
        let ext = ns.pathExtension
        let filename = (ns.lastPathComponent as NSString).deletingPathExtension
        let subdir = ns.deletingLastPathComponent

        if !subdir.isEmpty,
           let url = bundle.url(forResource: filename, withExtension: ext, subdirectory: subdir) {
            return url
        }
        if let url = bundle.url(forResource: filename, withExtension: ext) {
            return url
        }
        return nil
    }

    func cachedImage(for path: String, maxPixelSize: Int) -> UIImage? {
        cache.object(forKey: "\(path)#\(maxPixelSize)" as NSString)
    }

    func loadImage(for path: String, maxPixelSize: Int = 720, bundle: Bundle = .main) async -> UIImage? {
        let key = "\(path)#\(maxPixelSize)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let url = Self.resolveBundleURL(for: path, bundle: bundle) else {
            return nil
        }

        return await Task.detached(priority: .userInitiated) { [weak self] in
            guard let img = Self.downsample(url: url, maxPixelSize: maxPixelSize) else {
                return nil
            }
            let cost = Int(img.size.width * img.size.height * img.scale * img.scale * 4)
            self?.cache.setObject(img, forKey: key, cost: max(1, cost))
            return img
        }.value
    }

    func prefetch(paths: [String], maxPixelSize: Int = 360) {
        let limited = Array(paths.prefix(10))
        Task.detached(priority: .utility) {
            for path in limited {
                _ = await self.loadImage(for: path, maxPixelSize: maxPixelSize)
            }
        }
    }

    private static func downsample(url: URL, maxPixelSize: Int) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(64, maxPixelSize)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        return UIImage(cgImage: cgImage)
    }
}

struct RetinaBundleImage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let relativePath: String?
    var fallbackSymbol: String = "photo"
    var maxPixelSize: Int = 600
    var contentMode: ContentMode = .fill

    @State private var loadedImage: UIImage?
    @State private var didAttemptLoad = false

    var body: some View {
        ZStack {
            if let loadedImage {
                Image(uiImage: loadedImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(reduceMotion ? .identity : .opacity)
            } else {
                Rectangle()
                    .fill(Color.atletSecondarySurface)
                    .overlay {
                        if didAttemptLoad {
                            Image(systemName: fallbackSymbol)
                                .font(.title2.weight(.medium))
                                .foregroundStyle(Color.atletTextSecondary.opacity(0.65))
                        } else {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
            }
        }
        .task(id: relativePath ?? "") {
            guard let relativePath, !relativePath.isEmpty else {
                loadedImage = nil
                didAttemptLoad = true
                return
            }
            if let cached = RetinaImageLoader.shared.cachedImage(for: relativePath, maxPixelSize: maxPixelSize) {
                loadedImage = cached
                didAttemptLoad = true
                return
            }
            didAttemptLoad = false
            let img = await RetinaImageLoader.shared.loadImage(for: relativePath, maxPixelSize: maxPixelSize)
            withAnimation(AtletAnimation.gentle(reduceMotion: reduceMotion)) {
                loadedImage = img
                didAttemptLoad = true
            }
        }
    }
}
