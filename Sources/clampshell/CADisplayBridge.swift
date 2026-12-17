import AppKit
import CoreGraphics
import Foundation

/// One display mode as macOS offers it through the private QuartzCore class
/// `CADisplay`. Each mode bundles resolution, refresh rate, bit depth, colour
/// mode and HDR state, so choosing one mode sets all of them together.
struct DisplayModeInfo {
    /// The underlying `CADisplayMode` object. Nil only for synthetic modes.
    let object: NSObject?
    let width: Int
    let height: Int
    let refreshHz: Double
    let bitDepth: Int
    /// For example "HDR10_RGBFullRange" or "YCbCr444LimitedRange".
    let colorMode: String
    /// For example "HDR10" or "SDR".
    let hdrMode: String
    let isVirtual: Bool
    /// CADisplayMode's own 64-bit identifier (`internalRepresentation`), if present.
    let id: UInt64?

    /// "RGB", "YCbCr 4:4:4", "YCbCr 4:2:2" or "YCbCr 4:2:0", parsed from colorMode.
    var encoding: String {
        if colorMode.contains("420") { return "YCbCr 4:2:0" }
        if colorMode.contains("422") { return "YCbCr 4:2:2" }
        if colorMode.contains("444") { return "YCbCr 4:4:4" }
        return "RGB"
    }

    /// "Full" or "Limited", parsed from colorMode.
    var range: String {
        if colorMode.contains("Limited") { return "Limited" }
        if colorMode.contains("Full") { return "Full" }
        return "?"
    }

    var isHDR: Bool { hdrMode != "SDR" }

    var summary: String {
        let hz = (refreshHz * 100).rounded() / 100
        return "\(width)x\(height) @ \(hz) Hz, \(bitDepth)-bit \(encoding) \(range), \(hdrMode)"
    }

    func sameMode(as other: DisplayModeInfo) -> Bool {
        if let a = id, let b = other.id { return a == b }
        if let a = object, let b = other.object { return a.isEqual(b) }
        return width == other.width && height == other.height
            && abs(refreshHz - other.refreshHz) < 0.01 && bitDepth == other.bitDepth
            && colorMode == other.colorMode && hdrMode == other.hdrMode
    }
}

/// A display as `CADisplay` reports it. Read-only: nothing here sets a mode.
struct CADisplayInfo {
    let displayID: CGDirectDisplayID
    let name: String
    let isExternal: Bool
    let current: DisplayModeInfo?
    let available: [DisplayModeInfo]
}

/// Read-only access to the private `CADisplay` class. Every selector is checked
/// with `responds(to:)` first, so a macOS update that removes one degrades to
/// missing data instead of a crash.
enum CADisplayBridge {
    static var isAvailable: Bool { NSClassFromString("CADisplay") != nil }

    static func displays() -> [CADisplayInfo] {
        guard let cls = NSClassFromString("CADisplay") as? NSObject.Type,
              cls.responds(to: NSSelectorFromString("displays")),
              let objects = cls.value(forKey: "displays") as? [NSObject] else { return [] }
        let screenNames = screenNamesByDisplayID()
        return objects.compactMap { object in
            guard let id = (read(object, "displayId") as? NSNumber)?.uint32Value else { return nil }
            let available = (read(object, "availableModes") as? [NSObject] ?? []).compactMap(mode)
            return CADisplayInfo(
                displayID: id,
                name: screenNames[id] ?? (read(object, "name") as? String ?? "Display \(id)"),
                isExternal: (read(object, "isExternal") as? NSNumber)?.boolValue ?? false,
                current: (read(object, "currentMode") as? NSObject).flatMap(mode),
                available: available
            )
        }
    }

    /// Re-reads one display after asking CADisplay to refresh itself with `-update`,
    /// and returns the raw display object alongside the parsed data.
    static func fresh(displayID: CGDirectDisplayID) -> (object: NSObject, info: CADisplayInfo)? {
        guard let cls = NSClassFromString("CADisplay") as? NSObject.Type,
              cls.responds(to: NSSelectorFromString("displays")),
              let objects = cls.value(forKey: "displays") as? [NSObject],
              let object = objects.first(where: { (read($0, "displayId") as? NSNumber)?.uint32Value == displayID })
        else { return nil }
        if object.responds(to: NSSelectorFromString("update")) {
            _ = object.perform(NSSelectorFromString("update"))
        }
        let available = (read(object, "availableModes") as? [NSObject] ?? []).compactMap(mode)
        let info = CADisplayInfo(
            displayID: displayID,
            name: screenNamesByDisplayID()[displayID] ?? (read(object, "name") as? String ?? "Display \(displayID)"),
            isExternal: (read(object, "isExternal") as? NSNumber)?.boolValue ?? false,
            current: (read(object, "currentMode") as? NSObject).flatMap(mode),
            available: available
        )
        return (object, info)
    }

    private static func mode(_ object: NSObject) -> DisplayModeInfo? {
        guard let width = (read(object, "width") as? NSNumber)?.intValue,
              let height = (read(object, "height") as? NSNumber)?.intValue,
              width > 0, height > 0,
              let refresh = (read(object, "refreshRate") as? NSNumber)?.doubleValue,
              let depth = (read(object, "bitDepth") as? NSNumber)?.intValue,
              let colorMode = read(object, "colorMode") as? String,
              let hdrMode = read(object, "hdrMode") as? String else { return nil }
        return DisplayModeInfo(
            object: object, width: width, height: height, refreshHz: refresh,
            bitDepth: depth, colorMode: colorMode, hdrMode: hdrMode,
            isVirtual: (read(object, "isVirtual") as? NSNumber)?.boolValue ?? false,
            id: (read(object, "internalRepresentation") as? NSNumber)?.uint64Value
        )
    }

    private static func read(_ object: NSObject, _ key: String) -> Any? {
        guard object.responds(to: NSSelectorFromString(key)) else { return nil }
        return object.value(forKey: key)
    }

    private static func screenNamesByDisplayID() -> [CGDirectDisplayID: String] {
        var names: [CGDirectDisplayID: String] = [:]
        for screen in NSScreen.screens {
            if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                names[number.uint32Value] = screen.localizedName
            }
        }
        return names
    }
}
