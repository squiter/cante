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

    private static let homebrewCandidates = [
        "/opt/homebrew/bin/cante",
        "/usr/local/bin/cante"
    ]

    public var isEnabled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    public func installedExecutablePath() -> String? {
        guard let data = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let args = plist["ProgramArguments"] as? [String],
              let first = args.first,
              !first.isEmpty else {
            return nil
        }

        return first
    }

    public func setEnabled(_ enabled: Bool, canteExecutablePath: String? = nil) throws {
        if enabled {
            let executablePath = try canteExecutablePath ?? resolveCanteExecutablePath()
            try writePlist(canteExecutablePath: executablePath)
        } else {
            try removePlist()
        }
    }

    @discardableResult
    public func syncExecutablePathIfEnabled(
        currentExecutableURL: URL? = Bundle.main.executableURL
    ) throws -> Bool {
        guard isEnabled else {
            return false
        }

        let resolvedPath = try resolveCanteExecutablePath(currentExecutableURL: currentExecutableURL)
        let currentPath = installedExecutablePath()

        if currentPath == resolvedPath {
            return false
        }

        if Self.isDevBuildPath(resolvedPath),
           let currentPath,
           !Self.isDevBuildPath(currentPath),
           FileManager.default.isExecutableFile(atPath: currentPath) {
            return false
        }

        try writePlist(canteExecutablePath: resolvedPath)
        return true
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

    public func resolveCanteExecutablePath(
        currentExecutableURL: URL? = Bundle.main.executableURL,
        isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) throws -> String {
        let siblingPath = currentExecutableURL?
            .deletingLastPathComponent()
            .appendingPathComponent("cante")
            .path

        if let siblingPath, isExecutable(siblingPath) {
            if let homebrewBin = Self.normalizedHomebrewBinPath(for: siblingPath, isExecutable: isExecutable) {
                return homebrewBin
            }

            if !Self.isDevBuildPath(siblingPath) {
                return siblingPath
            }
        }

        for path in Self.homebrewCandidates where isExecutable(path) {
            return path
        }

        if let siblingPath, isExecutable(siblingPath) {
            return siblingPath
        }

        throw LaunchAgentError.canteBinaryNotFound
    }

    static func normalizedHomebrewBinPath(
        for executablePath: String,
        isExecutable: (String) -> Bool
    ) -> String? {
        let components = URL(fileURLWithPath: executablePath).standardizedFileURL.pathComponents
        guard let cellarIndex = components.firstIndex(of: "Cellar"),
              cellarIndex >= 1,
              cellarIndex + 1 < components.count,
              components[cellarIndex + 1] == "cante" else {
            return nil
        }

        let prefixComponents = components[..<cellarIndex]
        let prefixURL = prefixComponents.dropFirst().reduce(URL(fileURLWithPath: "/")) { partial, component in
            partial.appendingPathComponent(component, isDirectory: true)
        }
        let binPath = prefixURL
            .appendingPathComponent("bin", isDirectory: true)
            .appendingPathComponent("cante")
            .path

        return isExecutable(binPath) ? binPath : nil
    }

    static func isDevBuildPath(_ executablePath: String) -> Bool {
        URL(fileURLWithPath: executablePath)
            .standardizedFileURL
            .pathComponents
            .contains(".build")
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
