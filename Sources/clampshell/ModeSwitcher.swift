import CoreGraphics
import Foundation

/// The only code in clampshell that changes a display mode. It asks macOS's own
/// CADisplay to switch, so WindowServer applies the change; it never calls the
/// framebuffer directly.
enum ModeSwitcher {
    struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// Switches `displayID` to `target`, then waits for macOS to report it.
    ///
    /// Guards, all checked against a fresh read taken immediately before the switch:
    /// the target must still be in the display's offered list, must not be virtual,
    /// and must have the same resolution as the current mode.
    static func switchMode(displayID: CGDirectDisplayID, to target: DisplayModeInfo,
                           timeout: TimeInterval = 5) -> Result<DisplayModeInfo, Failure> {
        guard let (object, info) = CADisplayBridge.fresh(displayID: displayID), info.isExternal,
              let current = info.current else {
            return .failure(Failure("display \(displayID) not found or not external"))
        }
        if current.sameMode(as: target) { return .success(current) }
        guard let offered = info.available.first(where: { $0.sameMode(as: target) }),
              let modeObject = offered.object else {
            return .failure(Failure("target mode is no longer offered; nothing changed"))
        }
        guard !offered.isVirtual else { return .failure(Failure("target is a virtual mode; refused")) }
        guard offered.width == current.width, offered.height == current.height else {
            return .failure(Failure("target has a different resolution; refused"))
        }

        let selector = NSSelectorFromString("setCurrentMode:")
        guard let klass = object_getClass(object), let method = class_getInstanceMethod(klass, selector) else {
            return .failure(Failure("setCurrentMode: is not available on this macOS"))
        }
        typealias SetCurrentMode = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        let setCurrentMode = unsafeBitCast(method_getImplementation(method), to: SetCurrentMode.self)
        setCurrentMode(object, selector, modeObject)

        // setCurrentMode: returns nothing, so confirm from fresh reads.
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            if let now = CADisplayBridge.fresh(displayID: displayID)?.info.current, now.sameMode(as: offered) {
                return .success(now)
            }
        }
        let now = CADisplayBridge.fresh(displayID: displayID)?.info.current
        return .failure(Failure("macOS did not report the new mode within \(Int(timeout)) s (now: \(now?.summary ?? "unknown"))"))
    }
}
