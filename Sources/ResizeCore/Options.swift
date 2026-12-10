import Foundation
import UniformTypeIdentifiers

public enum ResizeMethod: Int, CaseIterable, Codable, Sendable, Identifiable {
    case none, percent, width, height, fit, crop, cropThenFit

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .none: "Do not resize"
        case .percent: "Scale by percent"
        case .width: "Scale by width"
        case .height: "Scale by height"
        case .fit: "Fit to rectangle"
        case .crop: "Crop to aspect ratio"
        case .cropThenFit: "Crop to aspect ratio, then fit"
        }
    }

    public var usesWidth: Bool { [.width, .fit, .crop, .cropThenFit].contains(self) }
    public var usesHeight: Bool { [.height, .fit, .crop, .cropThenFit].contains(self) }
    public var usesPercent: Bool { self == .percent }
    public var canUpscale: Bool { ![.none, .crop].contains(self) }
}

public enum WatermarkPlacement: Int, CaseIterable, Codable, Sendable, Identifiable {
    case none, topLeft, top, topRight, left, center, right, bottomLeft, bottom, bottomRight, stretch

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .none: "No watermark"
        case .topLeft: "Top left"
        case .top: "Top"
        case .topRight: "Top right"
        case .left: "Left"
        case .center: "Center"
        case .right: "Right"
        case .bottomLeft: "Bottom left"
        case .bottom: "Bottom"
        case .bottomRight: "Bottom right"
        case .stretch: "Center (stretch)"
        }
    }
}

public enum OutputFormat: Int, CaseIterable, Codable, Sendable, Identifiable {
    case jpeg, png, tiff, heic

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .jpeg: "JPEG"
        case .png: "PNG"
        case .tiff: "TIFF"
        case .heic: "HEIC"
        }
    }

    public var utType: UTType {
        switch self {
        case .jpeg: .jpeg
        case .png: .png
        case .tiff: .tiff
        case .heic: .heic
        }
    }

    public var fileExtension: String {
        switch self {
        case .jpeg: "jpg"
        case .png: "png"
        case .tiff: "tif"
        case .heic: "heic"
        }
    }

    public var isLossy: Bool { self == .jpeg || self == .heic }
    public var supportsAlpha: Bool { self != .jpeg }
}

public enum OutputColorSpace: Int, CaseIterable, Codable, Sendable, Identifiable {
    case original, sRGB, displayP3, adobeRGB

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .original: "Original color space"
        case .sRGB: "sRGB"
        case .displayP3: "Display P3"
        case .adobeRGB: "Adobe RGB (1998)"
        }
    }
}

public enum MetadataMode: Int, CaseIterable, Codable, Sendable, Identifiable {
    case removeAll, keepAll, keepAllButLocation

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .removeAll: "Remove all"
        case .keepAll: "Keep all"
        case .keepAllButLocation: "Keep all except location"
        }
    }
}

public struct RGBA: Codable, Equatable, Sendable {
    public var r, g, b, a: Double
    public init(r: Double, g: Double, b: Double, a: Double) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }
}

/// An additional output size saved alongside the main one. It uses the same
/// resize method; only the numbers and the name suffix differ.
public struct ExtraSize: Codable, Equatable, Sendable, Identifiable {
    public var id = UUID()
    public var width: Int
    public var height: Int
    public var percent: Double
    public var suffix: String

    public init(width: Int, height: Int, percent: Double, suffix: String) {
        self.width = width
        self.height = height
        self.percent = percent
        self.suffix = suffix
    }

    var cleanSuffix: String { ResizeOptions.clean(suffix) }
}

/// Every setting the window exposes. Defaults match the Resize Master
/// settings that were in use when this app replaced it.
public struct ResizeOptions: Codable, Equatable, Sendable {
    public var copyNonImageFiles = true
    /// Write each result into the original's folder instead of a chosen folder.
    public var saveBesideOriginals = false
    /// Added to every output name, e.g. "-1200" makes photo.jpg -> photo-1200.jpg.
    public var fileSuffix = ""
    public var warnBeforeOverwriting = false

    public var method: ResizeMethod = .height
    public var width = 1600
    public var height = 1200
    public var percent = 100.0
    public var scaleDownOnly = true
    /// More sizes to save from each image in the same run.
    public var extraSizes: [ExtraSize] = []

    public var metadata: MetadataMode = .removeAll
    public var addArtistCopyright = false
    public var artist = ""
    public var copyright = ""
    public var overwriteDPI = false
    public var dpi = 72

    public var watermarkPlacement: WatermarkPlacement = .none
    public var watermarkPath: String?
    /// Security-scoped bookmark for the watermark, so a sandboxed build can
    /// reopen it on later launches. The path is kept for display.
    public var watermarkBookmark: Data?
    public var watermarkDx = 0
    public var watermarkDy = 0
    /// Watermark width as a percentage of the picture's width; 0 keeps its own size.
    public var watermarkSize = 0
    /// 1–100.
    public var watermarkOpacity = 100

    public var background = RGBA(r: 1, g: 1, b: 1, a: 0)
    public var format: OutputFormat = .jpeg
    public var colorSpace: OutputColorSpace = .original
    public var quality = 70

    public var lastDestination: String?

    public init() {}

    /// The suffix with characters that can't appear in file names removed.
    public var cleanSuffix: String { Self.clean(fileSuffix) }

    static func clean(_ suffix: String) -> String {
        String(suffix.filter { $0 != "/" && $0 != ":" }).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether extra sizes apply: "Do not resize" and "Crop to aspect ratio"
    /// produce one size whatever the numbers say.
    public var usesExtraSizes: Bool { !extraSizes.isEmpty && method != .none && method != .crop }

    /// One set of options per output size: the main size first, then each
    /// extra size with its own numbers and suffix.
    public var outputSizes: [ResizeOptions] {
        var main = self
        main.extraSizes = []
        guard usesExtraSizes else { return [main] }
        return [main] + extraSizes.map { size in
            var o = main
            o.width = size.width
            o.height = size.height
            o.percent = size.percent
            o.fileSuffix = size.cleanSuffix
            return o
        }
    }

    /// A message for the first setting that would make resizing fail, or nil.
    public var validationError: String? {
        if method.usesWidth && method.usesHeight && (width <= 0 || height <= 0) {
            return "Width and height must be greater than zero."
        }
        if method.usesWidth && width <= 0 { return "Width must be greater than zero." }
        if method.usesHeight && height <= 0 { return "Height must be greater than zero." }
        if method.usesPercent && percent <= 0 { return "Percent must be greater than zero." }
        if overwriteDPI && dpi <= 0 { return "DPI must be greater than zero." }
        if saveBesideOriginals && cleanSuffix.isEmpty {
            return "Add a name suffix (like -1200) when saving next to the originals, so the originals are never replaced."
        }
        if usesExtraSizes {
            for (i, size) in extraSizes.enumerated() {
                let n = "Extra size \(i + 1)"
                if method.usesWidth && size.width <= 0 { return "\(n): width must be greater than zero." }
                if method.usesHeight && size.height <= 0 { return "\(n): height must be greater than zero." }
                if method.usesPercent && size.percent <= 0 { return "\(n): percent must be greater than zero." }
                if size.cleanSuffix.isEmpty { return "\(n) needs a name suffix (like -600) so its files don’t replace the main size." }
            }
            let suffixes = outputSizes.map { $0.cleanSuffix.lowercased() }
            if Set(suffixes).count != suffixes.count {
                return "Each size needs a different name suffix, or their files would replace each other."
            }
        }
        if watermarkPlacement != .none && (watermarkPath ?? "").isEmpty {
            return "Choose a watermark image, or set the watermark to None."
        }
        return nil
    }
}

extension ResizeOptions {
    private enum LegacyKeys: String, CodingKey { case copyMetadata }

    // Decode field by field so settings saved by an older build still load
    // after new fields are added.
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ key: CodingKeys, _ current: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? current
        }
        copyNonImageFiles = v(.copyNonImageFiles, copyNonImageFiles)
        saveBesideOriginals = v(.saveBesideOriginals, saveBesideOriginals)
        fileSuffix = v(.fileSuffix, fileSuffix)
        warnBeforeOverwriting = v(.warnBeforeOverwriting, warnBeforeOverwriting)
        method = v(.method, method)
        width = v(.width, width)
        height = v(.height, height)
        percent = v(.percent, percent)
        scaleDownOnly = v(.scaleDownOnly, scaleDownOnly)
        extraSizes = v(.extraSizes, extraSizes)
        if let mode = try? c.decodeIfPresent(MetadataMode.self, forKey: .metadata) {
            metadata = mode
        } else {
            // Settings saved before the three-way choice stored a yes/no.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            let copied = (try? legacy.decodeIfPresent(Bool.self, forKey: .copyMetadata)) ?? false
            metadata = copied ? .keepAll : .removeAll
        }
        addArtistCopyright = v(.addArtistCopyright, addArtistCopyright)
        artist = v(.artist, artist)
        copyright = v(.copyright, copyright)
        overwriteDPI = v(.overwriteDPI, overwriteDPI)
        dpi = v(.dpi, dpi)
        watermarkPlacement = v(.watermarkPlacement, watermarkPlacement)
        watermarkPath = v(.watermarkPath, watermarkPath)
        watermarkBookmark = v(.watermarkBookmark, watermarkBookmark)
        watermarkDx = v(.watermarkDx, watermarkDx)
        watermarkDy = v(.watermarkDy, watermarkDy)
        watermarkSize = v(.watermarkSize, watermarkSize)
        watermarkOpacity = v(.watermarkOpacity, watermarkOpacity)
        background = v(.background, background)
        format = v(.format, format)
        colorSpace = v(.colorSpace, colorSpace)
        quality = v(.quality, quality)
        lastDestination = v(.lastDestination, lastDestination)
    }
}
