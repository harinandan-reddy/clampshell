import CoreGraphics
import Foundation

/// Brings one display back within its rule. Refresh rate first (public API),
/// then the colour mode at that timing (CADisplay). Each pass re-reads the
/// display and re-plans, so every decision is made on fresh data.
enum Enforcer {
    enum Outcome { case compliant, fixed, skipped(String), failed(String) }

    static func enforce(displayID: CGDirectDisplayID, rule: Rule, log: (String) -> Void) -> Outcome {
        if CGDisplayIsAsleep(displayID) != 0 { return .skipped("display is asleep") }
        var changed = false
        for pass in 1...3 {
            guard let info = CADisplayBridge.fresh(displayID: displayID)?.info, let current = info.current else {
                return .failed("display not readable")
            }
            switch Planner.plan(current: current, available: info.available, rule: rule) {
            case .compliant:
                return changed ? .fixed : .compliant
            case .noCandidate(let reasons):
                return .failed(reasons.joined(separator: "; "))
            case .change(let target, let reasons):
                reasons.forEach { log("problem: \($0)") }
                if abs(target.refreshHz - current.refreshHz) > 0.01 {
                    log("pass \(pass): refresh \(Planner.round2(current.refreshHz)) -> \(Planner.round2(target.refreshHz)) Hz (public CoreGraphics API)")
                    if case .failure(let error) = RefreshSwitcher.setRefresh(displayID: displayID, targetHz: target.refreshHz) {
                        return .failed(error.description)
                    }
                } else {
                    log("pass \(pass): colour mode -> \(target.summary) (CADisplay)")
                    if case .failure(let error) = ModeSwitcher.switchMode(displayID: displayID, to: target) {
                        return .failed(error.description)
                    }
                }
                changed = true
            }
        }
        return .failed("still outside the rule after 3 passes")
    }
}
