import Foundation

/// Per-display rules, loaded from ~/.config/clampshell/config.json.
struct Config: Codable {
    var displays: [Rule]

    static var defaultPath: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/clampshell/config.json")
    }

    /// Returns nil when the file does not exist.
    static func load(from path: URL) throws -> Config? {
        guard FileManager.default.fileExists(atPath: path.path) else { return nil }
        return try JSONDecoder().decode(Config.self, from: Data(contentsOf: path))
    }

    func rule(forDisplayNamed name: String) -> Rule? {
        displays.first { $0.matches(name: name) }
    }

    static let example = """
    {
      "displays": [
        {
          "match": { "nameContains": "LG TV" },
          "maxRefreshHz": 120,
          "maxDepth": 10,
          "maxDepthAboveHz": 100,
          "prefer": { "encoding": "RGB", "range": "Full" },
          "keepHDR": true
        }
      ]
    }
    """
}

struct Rule: Codable {
    struct Match: Codable {
        /// Case-insensitive substring of the display name. Omit to match every external display.
        var nameContains: String?
    }

    struct Prefer: Codable {
        /// "RGB", "YCbCr 4:4:4", "YCbCr 4:2:2" or "YCbCr 4:2:0".
        var encoding: String?
        /// "Full" or "Limited".
        var range: String?
    }

    var match: Match?
    /// Never run above this refresh rate.
    var maxRefreshHz: Double?
    /// Never use more bits per colour than this...
    var maxDepth: Int?
    /// ...at or above this refresh rate. Omit to apply maxDepth at every refresh rate.
    var maxDepthAboveHz: Double?
    var prefer: Prefer?
    /// Keep the current HDR state (on or off) when picking a replacement mode. Default true.
    var keepHDR: Bool?

    func matches(name: String) -> Bool {
        guard let text = match?.nameContains, !text.isEmpty else { return true }
        return name.localizedCaseInsensitiveContains(text)
    }
}
