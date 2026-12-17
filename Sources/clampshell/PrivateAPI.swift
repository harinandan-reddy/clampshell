import Foundation
import IOKit

/// Private IOMobileFramebuffer calls, loaded at runtime so a missing symbol
/// on a future macOS degrades to an error message instead of a crash at launch.
///
/// Signatures follow nachmore/mac-display and olekovin/mac-rgb-lock, which
/// confirmed them by disassembly on macOS 26.
struct APIError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

enum IOMFB {
    typealias OpenFn = @convention(c) (
        io_service_t, mach_port_t, UInt32, UnsafeMutablePointer<OpaquePointer?>
    ) -> kern_return_t
    typealias GetModeFn = @convention(c) (
        OpaquePointer, UnsafeMutablePointer<UInt32>, UnsafeMutablePointer<UInt32>
    ) -> kern_return_t

    static let path =
        "/System/Library/PrivateFrameworks/IOMobileFramebuffer.framework/IOMobileFramebuffer"
    static let handle: UnsafeMutableRawPointer? = dlopen(path, RTLD_NOW)

    static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    static let open = symbol("IOMobileFramebufferOpen", as: OpenFn.self)
    static let getDigitalOutMode = symbol("IOMobileFramebufferGetDigitalOutMode", as: GetModeFn.self)

    /// Reads the live (first, second) ID pair. Callers work out which is the
    /// colour ID and which is the timing ID by checking both against the registry.
    static func readMode(service: io_service_t) -> Result<(UInt32, UInt32), APIError> {
        guard let open, let getDigitalOutMode else {
            return .failure(APIError("IOMobileFramebuffer symbols not found on this macOS"))
        }
        var ref: OpaquePointer?
        let openResult = open(service, mach_task_self_, 0, &ref)
        guard openResult == KERN_SUCCESS, let ref else {
            return .failure(APIError(String(format: "IOMobileFramebufferOpen failed: 0x%08x", openResult)))
        }
        var first: UInt32 = 0
        var second: UInt32 = 0
        let getResult = getDigitalOutMode(ref, &first, &second)
        guard getResult == KERN_SUCCESS else {
            return .failure(APIError(String(format: "GetDigitalOutMode failed: 0x%08x", getResult)))
        }
        return .success((first, second))
    }
}
