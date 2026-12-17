import ArgumentParser
import Foundation

@main
struct Clampshell: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "clampshell",
        abstract: "Keep an external display's link in a mode it can actually hold.",
        discussion: "Planned commands: apply, watch, reset. See README.md.",
        version: "0.1.0",
        subcommands: [Status.self]
    )
}

struct Status: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Show each external display's live mode and the colour modes its timing allows (read-only)."
    )

    @Flag(name: .shortAndLong, help: "Also list every timing the display offers.")
    var all = false

    @Option(name: .shortAndLong, help: "Only show displays whose name contains this text.")
    var display: String?

    func run() throws {
        let code = status(showAllTimings: all, nameFilter: display)
        if code != 0 { throw ExitCode(code) }
    }
}
