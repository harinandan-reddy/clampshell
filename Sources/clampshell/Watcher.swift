import AppKit
import CoreGraphics
import Foundation

/// Long-running enforcer. Re-checks every external display after display
/// reconfigurations (reconnect, lid close, mode change), after wake, and on a
/// slow timer in case an event is missed. All changes go through Enforcer.
final class Watcher {
    private let configPath: URL
    private let interval: TimeInterval
    private let settle: TimeInterval
    private var pending: DispatchWorkItem?
    private var systemAsleep = false
    private var failures: [CGDirectDisplayID: Int] = [:]
    private var notBefore: [CGDirectDisplayID: Date] = [:]
    private var timer: Timer?
    var verbose = false

    init(configPath: URL, interval: TimeInterval, settle: TimeInterval) {
        self.configPath = configPath
        self.interval = interval
        self.settle = settle
    }

    func start() {
        log("watch started (rules: \(configPath.path), check every \(Int(interval)) s, settle \(settle) s)")
        let context = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRegisterReconfigurationCallback({ _, flags, userInfo in
            guard !flags.contains(.beginConfigurationFlag), let userInfo else { return }
            let watcher = Unmanaged<Watcher>.fromOpaque(userInfo).takeUnretainedValue()
            if watcher.verbose { watcher.log("event: display reconfiguration flags=0x\(String(flags.rawValue, radix: 16))") }
            watcher.schedule("display change", after: watcher.settle)
        }, context)

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.systemAsleep = true
            self?.log("system going to sleep; pausing")
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.systemAsleep = false
            self?.schedule("wake", after: 3)
        }
        center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.schedule("screens woke", after: 3)
        }
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self, self.pending == nil else { return }   // an event check is already queued
            self.check(reason: "periodic", quiet: true)
        }
        schedule("start", after: 0)
    }

    /// Coalesces bursts of events into one check after they settle.
    func schedule(_ reason: String, after delay: TimeInterval) {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.pending = nil
            self?.check(reason: reason, quiet: false)
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func check(reason: String, quiet: Bool) {
        guard !systemAsleep else { return }
        let rules: Config
        do {
            guard let loaded = try Config.load(from: configPath) else {
                if !quiet { log("\(reason): no rules file at \(configPath.path)") }
                return
            }
            rules = loaded
        } catch {
            log("\(reason): rules file is invalid: \(error)")
            return
        }
        for info in CADisplayBridge.displays() where info.isExternal && info.current != nil {
            guard let rule = rules.rule(forDisplayNamed: info.name) else { continue }
            let id = info.displayID
            if let wait = notBefore[id], wait > Date() { continue }
            if verbose { log("\(reason): \(info.name) reads \(CADisplayBridge.fresh(displayID: id)?.info.current?.summary ?? "?")") }
            var lines: [String] = []
            let outcome = Enforcer.enforce(displayID: id, rule: rule) { lines.append($0) }
            switch outcome {
            case .compliant:
                failures[id] = 0
                if !quiet { log("\(reason): \(info.name) within the rules") }
            case .fixed:
                failures[id] = 0
                lines.forEach { log("\(reason): \(info.name): \($0)") }
                let now = CADisplayBridge.fresh(displayID: id)?.info.current?.summary ?? "?"
                log("\(reason): \(info.name) fixed -> \(now)")
            case .skipped(let why):
                if !quiet { log("\(reason): \(info.name) skipped: \(why)") }
            case .failed(let why):
                lines.forEach { log("\(reason): \(info.name): \($0)") }
                let count = (failures[id] ?? 0) + 1
                failures[id] = count
                let backoff = min(300, 15 * pow(2, Double(count - 1)))
                notBefore[id] = Date().addingTimeInterval(backoff)
                log("\(reason): \(info.name) FAILED (\(count) in a row): \(why); next try in \(Int(backoff)) s")
            }
        }
    }

    func log(_ message: String) {
        let stamp = ISO8601DateFormatter.string(from: Date(), timeZone: .current,
                                                formatOptions: [.withFullDate, .withFullTime, .withSpaceBetweenDateAndTime])
        print("\(stamp) \(message)")
        fflush(stdout)
    }
}
