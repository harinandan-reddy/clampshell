import Foundation

/// Decides whether a display's current mode breaks a rule and, if so, which
/// offered mode should replace it. Pure logic: it never touches the display.
enum Planner {
    enum Decision {
        case compliant
        case change(target: DisplayModeInfo, reasons: [String])
        case noCandidate(reasons: [String])
    }

    static func violations(of mode: DisplayModeInfo, rule: Rule) -> [String] {
        var problems: [String] = []
        if let maxHz = rule.maxRefreshHz, mode.refreshHz > maxHz + 0.5 {
            problems.append("refresh \(round2(mode.refreshHz)) Hz is above the \(round2(maxHz)) Hz limit")
        }
        if let maxDepth = rule.maxDepth, mode.bitDepth > maxDepth {
            let threshold = rule.maxDepthAboveHz ?? 0
            if mode.refreshHz >= threshold - 0.5 {
                let scope = rule.maxDepthAboveHz.map { " at \(round2($0)) Hz and above" } ?? ""
                problems.append("\(mode.bitDepth)-bit is above the \(maxDepth)-bit limit\(scope)")
            }
        }
        return problems
    }

    static func plan(current: DisplayModeInfo, available: [DisplayModeInfo], rule: Rule) -> Decision {
        let reasons = violations(of: current, rule: rule)
        if reasons.isEmpty { return .compliant }

        // Same resolution, a real (not virtual) mode, and one that obeys every rule.
        var candidates = available.filter {
            $0.width == current.width && $0.height == current.height && !$0.isVirtual
                && violations(of: $0, rule: rule).isEmpty
        }
        if rule.keepHDR ?? true {
            candidates = candidates.filter { $0.hdrMode == current.hdrMode }
        }
        guard !candidates.isEmpty else {
            return .noCandidate(reasons: reasons + ["no offered mode at \(current.width)x\(current.height) satisfies the rule"])
        }

        // Highest allowed refresh rate first, then the preferred encoding and range,
        // then the most bits, then the same colour mode as now.
        let best = candidates.max { a, b in score(a, current: current, rule: rule) < score(b, current: current, rule: rule) }!
        return .change(target: best, reasons: reasons)
    }

    private static func score(_ mode: DisplayModeInfo, current: DisplayModeInfo, rule: Rule) -> [Double] {
        let encodingMatch = rule.prefer?.encoding.map { mode.encoding.caseInsensitiveCompare($0) == .orderedSame ? 1.0 : 0.0 } ?? 0
        let rangeMatch = rule.prefer?.range.map { mode.range.caseInsensitiveCompare($0) == .orderedSame ? 1.0 : 0.0 } ?? 0
        return [
            (mode.refreshHz * 100).rounded(),
            encodingMatch,
            rangeMatch,
            Double(mode.bitDepth),
            mode.colorMode == current.colorMode ? 1 : 0,
        ]
    }

    static func round2(_ value: Double) -> Double { (value * 100).rounded() / 100 }
}

extension Array where Element == Double {
    static func < (lhs: [Double], rhs: [Double]) -> Bool { lhs.lexicographicallyPrecedes(rhs) }
}
