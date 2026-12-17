import Foundation
import IOKit

/// One colour mode (bit depth, encoding, range, transfer function) as macOS
/// publishes it in the IORegistry under ColorElements / ColorModes.
struct ColorMode {
    let id: Int
    let depth: Int
    let encoding: Int
    let range: Int
    let eotf: Int
    let isVirtual: Bool
    let score: Int?

    init?(_ dict: [String: Any]) {
        guard let id = dict.int("ID") else { return nil }
        self.id = id
        depth = dict.int("Depth") ?? 0
        encoding = dict.int("PixelEncoding") ?? -1
        range = dict.int("DynamicRange") ?? -1
        eotf = dict.int("EOTF") ?? -1
        isVirtual = dict.bool("IsVirtual") ?? false
        score = dict.int("Score")
    }

    /// Encoding names: 0 and 3 are confirmed by open-source code; 2 matches
    /// BetterDisplay's "YCbCr 4:2:2" label on the author's Mac; 1 is a guess.
    var encodingName: String {
        switch encoding {
        case 0: return "RGB"
        case 1: return "YCbCr 4:2:0?"
        case 2: return "YCbCr 4:2:2"
        case 3: return "YCbCr 4:4:4"
        default: return "enc=\(encoding)"
        }
    }

    var rangeName: String {
        switch range {
        case 0: return "Full"
        case 1: return "Limited"
        default: return "range=\(range)"
        }
    }

    /// 0 = SDR and 2 = PQ (HDR10) observed on macOS 27.3; others printed raw.
    var eotfName: String {
        switch eotf {
        case 0: return "SDR"
        case 2: return "HDR10 (PQ)"
        default: return "EOTF=\(eotf)"
        }
    }

    var summary: String { "\(depth)-bit \(encodingName) \(rangeName) \(eotfName)" }
}

/// One timing (resolution and refresh rate) plus the colour modes it allows.
struct Timing {
    let id: Int?
    let width: Int
    let height: Int
    let refreshHz: Double
    let colorModes: [ColorMode]
    let unsafeColorIDs: Set<Int>

    init(_ dict: [String: Any]) {
        id = dict.int("ID")
        let horizontal = dict["HorizontalAttributes"] as? [String: Any] ?? [:]
        let vertical = dict["VerticalAttributes"] as? [String: Any] ?? [:]
        width = horizontal.int("Active") ?? 0
        height = vertical.int("Active") ?? 0
        // SyncRate is 16.16 fixed point (3932160 = 60.0 Hz).
        let rate = vertical.int("SyncRate") ?? vertical.int("PreciseSyncRate") ?? 0
        refreshHz = Double(rate) / 65536.0
        colorModes = (dict["ColorModes"] as? [[String: Any]] ?? []).compactMap(ColorMode.init)
        unsafeColorIDs = Set((dict["UnsafeColorElementIDs"] as? [NSNumber] ?? []).map(\.intValue))
    }

    var summary: String { String(format: "%dx%d @ %.2f Hz", width, height, refreshHz) }
}

/// An external display's framebuffer node (IOMobileFramebufferShim with external = Yes).
struct ExternalFramebuffer {
    let service: io_service_t
    let registryPath: String
    let name: String
    let timings: [Timing]
    let colors: [ColorMode]

    static func all() -> [ExternalFramebuffer] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(
            kIOMainPortDefault, IOServiceMatching("IOMobileFramebufferShim"), &iterator
        ) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var result: [ExternalFramebuffer] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            guard property(service, "external") as? Bool == true else {
                IOObjectRelease(service)
                continue
            }
            var pathBuffer = [CChar](repeating: 0, count: 512)
            IORegistryEntryGetPath(service, "IOService", &pathBuffer)
            let timings = (property(service, "TimingElements") as? [[String: Any]] ?? []).map(Timing.init)
            let colors = (property(service, "ColorElements") as? [[String: Any]] ?? []).compactMap(ColorMode.init)
            result.append(ExternalFramebuffer(
                service: service,
                registryPath: String(cString: pathBuffer),
                name: displayName(service) ?? "External display",
                timings: timings,
                colors: colors
            ))
        }
        return result
    }

    private static func property(_ service: io_service_t, _ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue()
    }

    private static func displayName(_ service: io_service_t) -> String? {
        guard let attributes = property(service, "DisplayAttributes") as? [String: Any],
              let product = attributes["ProductAttributes"] as? [String: Any] else { return nil }
        return product["ProductName"] as? String
    }
}

extension Dictionary where Key == String, Value == Any {
    func int(_ key: String) -> Int? { (self[key] as? NSNumber)?.intValue }
    func bool(_ key: String) -> Bool? { (self[key] as? NSNumber)?.boolValue }
}
