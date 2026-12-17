import ArgumentParser
import CoreGraphics
import Foundation

/// Stage 2 test: the first real mode change, restricted to an allow-list of two
/// modes at the current timing. It refuses to run in any other starting state.
struct SelfTest: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "selftest-switch",
        abstract: "Test mode switching: 10-bit HDR10 RGB Full -> 10-bit HDR10 YCbCr 4:4:4 -> back, at the current timing.",
        shouldDisplay: false
    )

    @Option(name: .shortAndLong, help: "Display name filter.")
    var display: String

    @Flag(help: "Required: confirms you accept a brief blink on the display.")
    var yes = false

    func run() throws {
        guard yes else { print("Refusing without --yes."); throw ExitCode(64) }
        guard let info = CADisplayBridge.displays().first(where: {
            $0.isExternal && $0.current != nil && $0.name.localizedCaseInsensitiveContains(display)
        }), let start = info.current else {
            print("No external display matches \"\(display)\"."); throw ExitCode(1)
        }

        // Allow-list: start must be exactly 10-bit HDR10 RGB Full.
        guard start.bitDepth == 10, start.colorMode == "HDR10_RGBFullRange", start.hdrMode == "HDR10" else {
            print("Refusing: start mode must be 10-bit HDR10 RGB Full, but it is \(start.summary)."); throw ExitCode(65)
        }
        // Allow-list: the only other mode is 10-bit HDR10 YCbCr 4:4:4 at the identical timing.
        guard let other = info.available.first(where: {
            $0.width == start.width && $0.height == start.height && abs($0.refreshHz - start.refreshHz) < 0.01
                && $0.bitDepth == 10 && $0.colorMode == "HDR10_444LimitedRange" && $0.hdrMode == "HDR10" && !$0.isVirtual
        }) else {
            print("Refusing: no 10-bit HDR10 YCbCr 4:4:4 mode at the current timing."); throw ExitCode(65)
        }

        report("start", info.displayID, info.name)
        for (label, target) in [("switch to 4:4:4", other), ("switch back to RGB", start)] {
            print("== \(label): \(target.summary)")
            switch ModeSwitcher.switchMode(displayID: info.displayID, to: target) {
            case .success:
                Thread.sleep(forTimeInterval: 3)   // let the link settle before reading the hardware
                report("after \(label)", info.displayID, info.name)
            case .failure(let error):
                print("   FAILED: \(error)")
                report("after failure", info.displayID, info.name)
                throw ExitCode(2)
            }
        }
    }

    private func report(_ label: String, _ id: CGDirectDisplayID, _ name: String) {
        let mac = CADisplayBridge.fresh(displayID: id)?.info.current
        let hw = liveHardwareColor(forName: name)
        print("   [\(label)] macOS: \(mac?.summary ?? "?") | hardware: \(hw?.summary ?? "?")")
    }
}
