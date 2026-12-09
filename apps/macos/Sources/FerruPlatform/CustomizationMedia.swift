import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Native PNG decoding, separate from the portable resource and profile checks.
public enum CustomizationMedia {
    static func validate(_ data: Data, as kind: CustomizationEngine.ResourceKind) throws {
        // PCM container validation takes place in the portable engine before persistence.
        if kind != .sound { _ = try thumbnail(data, as: kind, pixels: 96) }
    }

    public static func thumbnail(_ data: Data, as kind: CustomizationEngine.ResourceKind, pixels: Int = 320) throws -> CGImage {
        let maximum = kind == .cursor ? 256 : 2048
        guard kind != .sound,
              data.count <= CustomizationEngine.assetLimit,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetType(source) as String? == UTType.png.identifier,
              CGImageSourceGetCount(source) == 1,
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, (1...maximum).contains(width),
              let height = properties[kCGImagePropertyPixelHeight] as? Int, (1...maximum).contains(height),
              let preview = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: min(max(pixels, 1), 512),
                  kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else {
            throw CustomizationEngine.Failure(code: "invalid_asset")
        }
        return preview
    }
}
