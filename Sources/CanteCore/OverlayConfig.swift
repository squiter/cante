import Foundation

public enum OverlaySize: String, CaseIterable, Equatable {
    case small
    case medium
    case large

    public var displayName: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    public var scale: CGFloat {
        switch self {
        case .small: return 0.7
        case .medium: return 1.0
        case .large: return 1.3
        }
    }
}

public enum OverlayTheme: String, CaseIterable, Equatable {
    case glassDark = "glass-dark"
    case glassLight = "glass-light"
    case solidDark = "solid-dark"
    case solidLight = "solid-light"
    case clear = "clear"

    public var displayName: String {
        switch self {
        case .glassDark: return "Glass Dark"
        case .glassLight: return "Glass Light"
        case .solidDark: return "Solid Dark"
        case .solidLight: return "Solid Light"
        case .clear: return "Clear"
        }
    }

    public var isLightPalette: Bool {
        switch self {
        case .glassLight, .solidLight: return true
        case .glassDark, .solidDark, .clear: return false
        }
    }

    public var usesBackdropBlur: Bool {
        switch self {
        case .glassDark, .glassLight: return true
        case .solidDark, .solidLight, .clear: return false
        }
    }

    public var forcesTextShadow: Bool {
        self == .clear
    }
}

public enum OverlayCloseAction: String, CaseIterable, Equatable {
    case hide
    case quit

    public var displayName: String {
        switch self {
        case .hide: return "Hide overlay (keep menu bar icon)"
        case .quit: return "Quit Cante"
        }
    }
}

public struct OverlayConfig: Equatable {
    public var theme: OverlayTheme
    public var textShadow: Bool
    public var size: OverlaySize
    public var singleLine: Bool
    public var clickThrough: Bool
    public var closeAction: OverlayCloseAction

    public var opaqueBackground: Bool {
        theme == .solidDark || theme == .solidLight
    }

    public static let defaults = OverlayConfig(
        theme: .glassDark,
        textShadow: false,
        size: .medium,
        singleLine: false,
        clickThrough: false,
        closeAction: .hide
    )

    public init(
        theme: OverlayTheme = .glassDark,
        textShadow: Bool = false,
        size: OverlaySize = .medium,
        singleLine: Bool = false,
        clickThrough: Bool = false,
        closeAction: OverlayCloseAction = .hide
    ) {
        self.theme = theme
        self.textShadow = textShadow
        self.size = size
        self.singleLine = singleLine
        self.clickThrough = clickThrough
        self.closeAction = closeAction
    }

    public static func defaultConfigFileURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("cante", isDirectory: true)
            .appendingPathComponent("config.json")
    }

    public static func load(
        arguments: [String],
        configURL: URL? = nil
    ) -> OverlayConfig {
        let url = configURL ?? defaultConfigFileURL()
        var config = loadFromFile(at: url) ?? .defaults
        config.apply(arguments: arguments)
        return config
    }

    public static func loadFromFile(at url: URL? = nil) -> OverlayConfig? {
        let resolvedURL = url ?? defaultConfigFileURL()

        guard let data = try? Data(contentsOf: resolvedURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let overlay = json["overlay"] as? [String: Any] ?? [:]

        let resolvedTheme: OverlayTheme
        if let rawTheme = overlay["theme"] as? String,
           let parsedTheme = OverlayTheme(rawValue: rawTheme) {
            resolvedTheme = parsedTheme
        } else if let legacyOpaque = overlay["opaqueBackground"] as? Bool, legacyOpaque {
            resolvedTheme = .solidDark
        } else {
            resolvedTheme = defaults.theme
        }

        return OverlayConfig(
            theme: resolvedTheme,
            textShadow: overlay["textShadow"] as? Bool ?? defaults.textShadow,
            size: (overlay["size"] as? String).flatMap(OverlaySize.init(rawValue:)) ?? defaults.size,
            singleLine: overlay["singleLine"] as? Bool ?? defaults.singleLine,
            clickThrough: overlay["clickThrough"] as? Bool ?? defaults.clickThrough,
            closeAction: (overlay["closeAction"] as? String)
                .flatMap(OverlayCloseAction.init(rawValue:)) ?? defaults.closeAction
        )
    }

    public func save(to url: URL? = nil) throws {
        let resolvedURL = url ?? Self.defaultConfigFileURL()
        try FileManager.default.createDirectory(
            at: resolvedURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        var root: [String: Any] = [:]
        if let existingData = try? Data(contentsOf: resolvedURL),
           let existingJSON = try? JSONSerialization.jsonObject(with: existingData) as? [String: Any] {
            root = existingJSON
        }

        var overlay = root["overlay"] as? [String: Any] ?? [:]
        overlay["theme"] = theme.rawValue
        overlay["opaqueBackground"] = opaqueBackground
        overlay["textShadow"] = textShadow
        overlay["size"] = size.rawValue
        overlay["singleLine"] = singleLine
        overlay["clickThrough"] = clickThrough
        overlay["closeAction"] = closeAction.rawValue
        root["overlay"] = overlay

        let data = try JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        )
        var output = data
        output.append(0x0A)
        try output.write(to: resolvedURL, options: .atomic)
    }

    public mutating func apply(arguments: [String]) {
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]

            switch argument {
            case "--text-shadow":
                textShadow = true
            case "--no-text-shadow":
                textShadow = false
            case "--opaque":
                theme = theme.isLightPalette ? .solidLight : .solidDark
            case "--no-opaque":
                if theme == .solidDark {
                    theme = .glassDark
                } else if theme == .solidLight {
                    theme = .glassLight
                }
            case "--single-line":
                singleLine = true
            case "--no-single-line":
                singleLine = false
            case "--click-through":
                clickThrough = true
            case "--no-click-through":
                clickThrough = false
            case "--size":
                if let value = arguments[safe: index + 1],
                   let parsed = OverlaySize(rawValue: value) {
                    size = parsed
                    index += 1
                }
            case "--theme":
                if let value = arguments[safe: index + 1],
                   let parsed = OverlayTheme(rawValue: value) {
                    theme = parsed
                    index += 1
                }
            default:
                if let value = parseInlineValue(argument, prefix: "--size=").flatMap(OverlaySize.init(rawValue:)) {
                    size = value
                } else if let value = parseInlineValue(argument, prefix: "--theme=").flatMap(OverlayTheme.init(rawValue:)) {
                    theme = value
                }
            }

            index += 1
        }
    }

    private func parseInlineValue(_ argument: String, prefix: String) -> String? {
        guard argument.hasPrefix(prefix) else {
            return nil
        }
        return String(argument.dropFirst(prefix.count))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
