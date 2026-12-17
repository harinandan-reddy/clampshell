import AppKit
import ArgumentParser
import Foundation

@main
struct Clampshell: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "clampshell",
        abstract: "Keep an external display's link in a mode it can actually hold.",
        discussion: "See README.md for the rules file and safety rules.",
        version: "0.3.0-dev",
        subcommands: [Status.self, Apply.self, Watch.self, ConfigCommand.self, SelfTest.self]
    )
}

struct Status: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Show each external display's live mode, as the hardware and as macOS report it (read-only)."
    )

    @Flag(name: .shortAndLong, help: "Also list every timing the display offers.")
    var all = false

    @Option(name: .shortAndLong, help: "Only show displays whose name contains this text.")
    var display: String?

    func run() throws {
        let code = status(showAllTimings: all, nameFilter: display)

        print("")
        print("macOS view (CADisplay, read-only):")
        guard CADisplayBridge.isAvailable else {
            print("   CADisplay is not available on this macOS")
            if code != 0 { throw ExitCode(code) }
            return
        }
        for info in CADisplayBridge.displays() where info.isExternal && info.current != nil {
            if let filter = display, !info.name.localizedCaseInsensitiveContains(filter) { continue }
            let current = info.current!
            print("== \(info.name) (display \(info.displayID)): \(info.available.count) modes offered")
            print("   current: \(current.summary)")
            if let hw = liveHardwareColor(forName: info.name) {
                let hwHDR = hw.eotf == 0 ? "SDR" : "HDR"
                let agree = hw.depth == current.bitDepth && hw.encodingName == current.encoding
                    && hw.rangeName == current.range && (hwHDR == "SDR") == !current.isHDR
                print("   hardware: \(hw.summary) -> \(agree ? "consistent" : "MISMATCH")")
            }
        }
        if code != 0 { throw ExitCode(code) }
    }
}

struct Apply: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Bring displays back within their rules: refresh rate first, then colour mode."
    )

    @Flag(help: "Show what would change and why, without changing anything.")
    var dryRun = false

    @Option(name: .shortAndLong, help: "Only consider displays whose name contains this text.")
    var display: String?

    @Option(help: "Path to the rules file (default: ~/.config/clampshell/config.json).")
    var config: String?

    @Option(help: "Plan as if the display were in another mode, given as <bits>@<hz>, for example 12@120 or 10@144.")
    var whatIf: String?

    func run() throws {
        if whatIf != nil && !dryRun {
            print("--what-if only works with --dry-run."); throw ExitCode(64)
        }
        let path = config.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) } ?? Config.defaultPath
        guard let rules = try Config.load(from: path) else {
            print("No rules file at \(path.path). Run 'clampshell config example' to see the format.")
            throw ExitCode(66)
        }
        let displays = CADisplayBridge.displays().filter { $0.isExternal && $0.current != nil }
        if displays.isEmpty { print("No external displays found."); throw ExitCode(1) }

        for info in displays {
            if let filter = display, !info.name.localizedCaseInsensitiveContains(filter) { continue }
            print("== \(info.name)")
            guard let rule = rules.rule(forDisplayNamed: info.name) else {
                print("   no rule matches this display; nothing to do")
                continue
            }
            if !dryRun {
                print("   current: \(info.current!.summary)")
                switch Enforcer.enforce(displayID: info.displayID, rule: rule, log: { print("   \($0)") }) {
                case .compliant: print("   within the rules; nothing to do")
                case .fixed: print("   fixed: \(CADisplayBridge.fresh(displayID: info.displayID)?.info.current?.summary ?? "?")")
                case .skipped(let why): print("   skipped: \(why)")
                case .failed(let why): print("   FAILED: \(why)"); throw ExitCode(2)
                }
                continue
            }
            var current = info.current!
            if let spec = whatIf {
                guard let pretend = pretendMode(spec, info: info) else {
                    print("   what-if: no offered mode matches \(spec) at \(current.width)x\(current.height)")
                    continue
                }
                print("   what-if: pretending the current mode is \(pretend.summary)")
                current = pretend
            } else {
                print("   current: \(current.summary)")
            }
            switch Planner.plan(current: current, available: info.available, rule: rule) {
            case .compliant:
                print("   within the rules; nothing to do")
            case .change(let target, let reasons):
                reasons.forEach { print("   problem: \($0)") }
                print("   would switch to: \(target.summary)")
                print("   (dry run: nothing was changed)")
            case .noCandidate(let reasons):
                reasons.forEach { print("   problem: \($0)") }
                print("   no safe replacement found; would leave the display alone")
            }
        }
    }

    /// Finds an offered mode at the current resolution with the given depth and
    /// refresh, preferring the current colour mode and HDR state.
    private func pretendMode(_ spec: String, info: CADisplayInfo) -> DisplayModeInfo? {
        let parts = spec.split(separator: "@")
        guard parts.count == 2, let bits = Int(parts[0]), let hz = Double(parts[1]),
              let current = info.current else { return nil }
        let matches = info.available.filter {
            $0.width == current.width && $0.height == current.height && !$0.isVirtual
                && $0.bitDepth == bits && abs($0.refreshHz - hz) < 0.5
        }
        return matches.first { $0.colorMode == current.colorMode && $0.hdrMode == current.hdrMode }
            ?? matches.first { $0.hdrMode == current.hdrMode }
            ?? matches.first
    }
}

struct ConfigCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "config",
        abstract: "Show where the rules file lives, an example, or check a rules file.",
        subcommands: [Path.self, Example.self, Check.self]
    )

    struct Path: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Print the default rules file path.")
        func run() { print(Config.defaultPath.path) }
    }

    struct Example: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Print an example rules file.")
        func run() { print(Config.example) }
    }

    struct Check: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Validate a rules file and show which displays each rule matches.")

        @Option(help: "Path to the rules file (default: ~/.config/clampshell/config.json).")
        var config: String?

        func run() throws {
            let path = config.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) } ?? Config.defaultPath
            guard let rules = try Config.load(from: path) else {
                print("No rules file at \(path.path)")
                throw ExitCode(66)
            }
            print("\(path.path): \(rules.displays.count) rule(s), valid JSON")
            let names = CADisplayBridge.displays().filter(\.isExternal).filter { $0.current != nil }.map(\.name)
            for (index, rule) in rules.displays.enumerated() {
                let matched = names.filter { rule.matches(name: $0) }
                print("  rule \(index + 1): matches \(matched.isEmpty ? "no connected display" : matched.joined(separator: ", "))")
            }
        }
    }
}

struct Watch: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Keep displays within their rules: re-check after reconnects, lid close, wake, and on a timer."
    )

    @Option(help: "Path to the rules file (default: ~/.config/clampshell/config.json).")
    var config: String?

    @Option(help: "Seconds between periodic checks.")
    var interval: Double = 10

    @Option(help: "Seconds to wait after a display change before checking.")
    var settle: Double = 2

    @Flag(help: "Log every display event and every reading.")
    var verbose = false

    func run() throws {
        let path = config.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) } ?? Config.defaultPath
        // Display reconfiguration callbacks and workspace notifications are only
        // delivered to a process with an app connection to WindowServer. A hidden
        // app (no Dock icon, no menu bar) provides that.
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let watcher = Watcher(configPath: path, interval: interval, settle: settle)
        watcher.verbose = verbose
        watcher.start()
        app.run()
    }
}
