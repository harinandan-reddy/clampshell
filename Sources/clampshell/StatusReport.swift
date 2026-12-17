import Foundation

/// Prints the live mode and the allowed colour modes for each external display.
/// Read-only: it opens the framebuffer and reads, it never sets anything.
func status(showAllTimings: Bool, nameFilter: String?) -> Int32 {
    let framebuffers = ExternalFramebuffer.all().filter { fb in
        !fb.timings.isEmpty && (nameFilter.map { fb.name.localizedCaseInsensitiveContains($0) } ?? true)
    }
    if framebuffers.isEmpty {
        print("No external displays found.")
        return 1
    }
    for fb in framebuffers {
        print("== \(fb.name)")
        print("   registry: \(fb.registryPath)")
        print("   timings: \(fb.timings.count), colour elements: \(fb.colors.count)")

        switch IOMFB.readMode(service: fb.service) {
        case .failure(let message):
            print("   live mode: unavailable (\(message))")
        case .success(let (first, second)):
            // The digital-out IDs are the registry element IDs plus 10000
            // (observed on macOS 27.3: live colour 10147 = registry colour 147,
            // live timing 10093 = registry timing 93; DisplayFixer's IDs fit too).
            let colorIDs = Set(fb.colors.map(\.id))
            let timingIDs = Set(fb.timings.compactMap(\.id))
            func registryID(_ raw: UInt32) -> Int { raw >= 10000 ? Int(raw) - 10000 : Int(raw) }
            let (colorID, timingID) = (registryID(first), registryID(second))
            guard colorIDs.contains(colorID), timingIDs.contains(timingID) else {
                print("   live mode: raw IDs (\(first), \(second)) — could not match them to the registry")
                continue
            }
            let timing = fb.timings.first { $0.id == timingID }
            let color = timing?.colorModes.first { $0.id == colorID } ?? fb.colors.first { $0.id == colorID }
            print("   live timing: #\(timingID) (digital-out \(second)) \(timing?.summary ?? "?")")
            print("   live colour: #\(colorID) (digital-out \(first)) \(color?.summary ?? "?")")

            if let timing {
                print("   colour modes allowed at this timing:")
                for mode in timing.colorModes where !mode.isVirtual {
                    let marks = [
                        mode.id == colorID ? "current" : nil,
                        timing.unsafeColorIDs.contains(mode.id) ? "UNSAFE" : nil,
                    ].compactMap { $0 }.joined(separator: ", ")
                    let score = mode.score.map { " score \($0)" } ?? ""
                    print("     #\(mode.id) \(mode.summary)\(score)\(marks.isEmpty ? "" : "  <- \(marks)")")
                }
            }
        }

        if showAllTimings {
            print("   all timings:")
            for timing in fb.timings {
                print("     #\(timing.id.map(String.init) ?? "?") \(timing.summary) (\(timing.colorModes.count) colour modes)")
            }
        }
    }
    return 0
}

/// The live hardware colour mode of the external framebuffer whose product name
/// contains `name`, read with the read-only IOMobileFramebufferGetDigitalOutMode.
func liveHardwareColor(forName name: String) -> ColorMode? {
    for fb in ExternalFramebuffer.all() where !fb.timings.isEmpty {
        guard name.localizedCaseInsensitiveContains(fb.name) || fb.name.localizedCaseInsensitiveContains(name) else { continue }
        guard case .success(let (first, _)) = IOMFB.readMode(service: fb.service) else { return nil }
        let colorID = first >= 10000 ? Int(first) - 10000 : Int(first)
        return fb.colors.first { $0.id == colorID }
    }
    return nil
}
