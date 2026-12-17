import CoreGraphics
import Foundation

/// Changes only the refresh rate, through Apple's public CoreGraphics display
/// configuration API (the same call System Settings and resolution switchers use).
/// Resolution, scaling and pixel size are kept exactly as they are.
enum RefreshSwitcher {
    static func setRefresh(displayID: CGDirectDisplayID, targetHz: Double,
                           timeout: TimeInterval = 10) -> Result<Double, ModeSwitcher.Failure> {
        guard let current = CGDisplayCopyDisplayMode(displayID) else {
            return .failure(.init("cannot read the current display mode"))
        }
        let options = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
        let modes = (CGDisplayCopyAllDisplayModes(displayID, options) as? [CGDisplayMode]) ?? []
        guard let mode = modes.first(where: {
            $0.width == current.width && $0.height == current.height
                && $0.pixelWidth == current.pixelWidth && $0.pixelHeight == current.pixelHeight
                && abs($0.refreshRate - targetHz) < 0.05 && $0.isUsableForDesktopGUI()
        }) else {
            return .failure(.init("no \(Planner.round2(targetHz)) Hz mode at \(current.width)x\(current.height) (\(current.pixelWidth)x\(current.pixelHeight) pixels)"))
        }

        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else {
            return .failure(.init("CGBeginDisplayConfiguration failed"))
        }
        guard CGConfigureDisplayWithDisplayMode(config, displayID, mode, nil) == .success else {
            CGCancelDisplayConfiguration(config)
            return .failure(.init("CGConfigureDisplayWithDisplayMode failed"))
        }
        // .permanently stores the choice like System Settings does, so macOS
        // prefers it after the next reconnect too.
        guard CGCompleteDisplayConfiguration(config, .permanently) == .success else {
            return .failure(.init("CGCompleteDisplayConfiguration failed"))
        }

        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            if let now = CADisplayBridge.fresh(displayID: displayID)?.info.current,
               abs(now.refreshHz - targetHz) < 0.05 {
                return .success(now.refreshHz)
            }
        }
        return .failure(.init("macOS did not report \(Planner.round2(targetHz)) Hz within \(Int(timeout)) s"))
    }
}
