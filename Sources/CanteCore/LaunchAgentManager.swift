import Foundation

public enum LaunchAgentError: LocalizedError {
    case canteBinaryNotFound

    public var errorDescription: String? {
        switch self {
        case .canteBinaryNotFound:
            return "Could not locate the `cante` executable next to this binary."
        }
    }
}

public struct LaunchAgentManager {
    public static let defaultLabel = "com.squiter.cante"

    public let label: String
    public let plistURL: URL
    public let logFileURL: URL

    public init(
        label: String = LaunchAgentManager.defaultLabel,
        plistURL: URL? = nil,
        logFileURL: URL? = nil
    ) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.label = label
        self.plistURL = plistURL ?? home
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(label).plist")
        self.logFileURL = logFileURL ?? home
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent("cante.log")
    }

    public var isEnabled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    public func setEnabled(_ enabled: Bool, canteExecutablePath: String? = nil) throws {
        if enabled {
            let executablePath = try canteExecutablePath ?? resolveCanteExecutablePath()
            try writePlist(canteExecutablePath: executablePath)
        } else {
            try removePlist()
        }
    }

    public func plistDictionary(canteExecutablePath: String) -> [String: Any] {
        [
            "Label": label,
            "ProgramArguments": [canteExecutablePath, "run", "--foreground"],
            "RunAtLoad": true,
            "StandardOutPath": logFileURL.path,
            "StandardErrorPath": logFileURL.path,
            "ProcessType": "Interactive"
        ]
    }

    public func resolveCanteExecutablePath() throws -> String {
        if let siblingURL = Bundle.main.executableURL?
            .deletingLastPathComponent()
            .appendingPathComponent("cante"),
           FileManager.default.isExecutableFile(atPath: siblingURL.path) {
            return siblingURL.path
        }

        let candidates = [
            "/opt/homebrew/bin/cante",
            "/usr/local/bin/cante"
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }

        throw LaunchAgentError.canteBinaryNotFound
    }

    private func writePlist(canteExecutablePath: String) throws {
        try FileManager.default.createDirectory(
            at: plistURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: logFileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let plist = plistDictionary(canteExecutablePath: canteExecutablePath)
        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )
        try data.write(to: plistURL, options: .atomic)
    }

    private func removePlist() throws {
        guard FileManager.default.fileExists(atPath: plistURL.path) else {
            return
        }
        try FileManager.default.removeItem(at: plistURL)
    }
}
