import AppKit
import CanteCore
import Foundation

final class LyricsView: NSVisualEffectView {
    private enum DisplayState {
        case idle
        case loading(title: String)
        case lyric(current: String, next: String?)
        case notFound(title: String)
    }

    var onCloseRequested: (() -> Void)?

    private let textLabel = NSTextField(labelWithString: "Cante")
    private let subtitleLabel = NSTextField(labelWithString: "No music playing")
    private let closeButton = NSButton(title: "x", target: nil, action: nil)
    private let solidBackingView = NSView()
    private var config: OverlayConfig
    private var displayState: DisplayState = .idle
    private var loadingTimer: Timer?
    private var dimTimer: Timer?
    private var loadingStep = 0
    private var dynamicConstraints: [NSLayoutConstraint] = []

    private var scale: CGFloat { config.size.scale }
    private var titleFontSize: CGFloat { 34 * scale }
    private var subtitleFontSize: CGFloat { 14 * scale }
    private var topPadding: CGFloat { 22 * scale }
    private var bottomPadding: CGFloat { 18 * scale }
    private var leadingPadding: CGFloat { 28 * scale }
    private var trailingPadding: CGFloat { 58 * scale }
    private var labelGap: CGFloat { 8 * scale }
    private var cornerRadius: CGFloat { 18 * scale }
    private var closeButtonSize: CGFloat { 24 * scale }
    private var closeButtonOffset: CGFloat { 14 * scale }
    private var closeButtonFontSize: CGFloat { 12 * scale }

    private var effectiveTextShadow: Bool {
        config.textShadow || config.theme.forcesTextShadow
    }

    private var titleColor: NSColor {
        if config.theme.isLightPalette {
            return NSColor(srgbRed: 0.08, green: 0.08, blue: 0.1, alpha: 0.96)
        }
        return .white
    }

    private var subtitleColor: NSColor {
        if config.theme.isLightPalette {
            return NSColor(srgbRed: 0.15, green: 0.15, blue: 0.18, alpha: 0.72)
        }
        return NSColor.white.withAlphaComponent(0.68)
    }

    private var closeButtonTint: NSColor {
        if config.theme.isLightPalette {
            return NSColor(srgbRed: 0.15, green: 0.15, blue: 0.18, alpha: 0.78)
        }
        return NSColor.white.withAlphaComponent(0.78)
    }

    private var shadowColor: NSColor {
        if config.theme.isLightPalette {
            return NSColor.white.withAlphaComponent(0.75)
        }
        return NSColor.black.withAlphaComponent(config.theme == .clear ? 0.95 : 0.85)
    }

    static func preferredSize(for config: OverlayConfig, availableWidth: CGFloat) -> NSSize {
        let baseHeight: CGFloat = config.singleLine ? 92 : 132
        let baseMaxWidth: CGFloat = 900
        let width = min(baseMaxWidth * config.size.scale, availableWidth - 80)
        let height = baseHeight * config.size.scale
        return NSSize(width: width, height: height)
    }

    init(frame frameRect: NSRect, config: OverlayConfig) {
        self.config = config
        super.init(frame: frameRect)
        configureViewHierarchy()
        applyConfig(config)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func applyConfig(_ newConfig: OverlayConfig) {
        self.config = newConfig

        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.masksToBounds = true

        applyThemeAppearance()
        applyTypographyAndLayout()
        renderCurrentState()
    }

    func showIdle() {
        stopLoading()
        cancelDim()
        displayState = .idle
        renderCurrentState()
    }

    func updateText(current: String, next: String?) {
        stopLoading()
        cancelDim()
        displayState = .lyric(current: current, next: next)
        renderCurrentState()
    }

    func startLoading(title: String = "Cante") {
        cancelDim()
        let resolved = title.isEmpty ? "Cante" : title
        displayState = .loading(title: resolved)
        renderCurrentState()

        guard loadingTimer == nil else {
            return
        }

        let timer = Timer(timeInterval: 0.45, repeats: true) { [weak self] _ in
            self?.advanceLoadingText()
        }

        RunLoop.main.add(timer, forMode: .common)
        loadingTimer = timer
    }

    func stopLoading() {
        loadingTimer?.invalidate()
        loadingTimer = nil
        loadingStep = 0
    }

    func showNotFound(title: String) {
        stopLoading()
        cancelDim()
        let resolved = title.isEmpty ? "Cante" : title
        displayState = .notFound(title: resolved)
        renderCurrentState()

        let timer = Timer(timeInterval: 2.5, repeats: false) { [weak self] _ in
            self?.dim()
        }

        RunLoop.main.add(timer, forMode: .common)
        dimTimer = timer
    }

    private func configureViewHierarchy() {
        wantsLayer = true
        blendingMode = .behindWindow

        solidBackingView.wantsLayer = true
        solidBackingView.translatesAutoresizingMaskIntoConstraints = false

        textLabel.alignment = .center
        textLabel.lineBreakMode = .byWordWrapping
        textLabel.maximumNumberOfLines = 2
        textLabel.translatesAutoresizingMaskIntoConstraints = false
        textLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        subtitleLabel.alignment = .center
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        closeButton.target = self
        closeButton.action = #selector(closeOverlay)
        closeButton.bezelStyle = .circular
        closeButton.toolTip = "Close overlay"
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        addSubview(solidBackingView)
        addSubview(textLabel)
        addSubview(subtitleLabel)
        addSubview(closeButton)

        NSLayoutConstraint.activate([
            solidBackingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            solidBackingView.trailingAnchor.constraint(equalTo: trailingAnchor),
            solidBackingView.topAnchor.constraint(equalTo: topAnchor),
            solidBackingView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    private func applyThemeAppearance() {
        solidBackingView.layer?.cornerRadius = cornerRadius
        solidBackingView.layer?.borderWidth = 0
        solidBackingView.layer?.borderColor = nil

        switch config.theme {
        case .glassDark:
            appearance = NSAppearance(named: .darkAqua)
            material = .hudWindow
            state = .active
            solidBackingView.isHidden = true
            layer?.backgroundColor = nil
        case .glassLight:
            appearance = NSAppearance(named: .aqua)
            material = .hudWindow
            state = .active
            solidBackingView.isHidden = true
            layer?.backgroundColor = nil
        case .solidDark:
            appearance = NSAppearance(named: .darkAqua)
            material = .hudWindow
            state = .inactive
            solidBackingView.isHidden = false
            solidBackingView.layer?.backgroundColor = NSColor(
                srgbRed: 0.06,
                green: 0.06,
                blue: 0.07,
                alpha: 0.94
            ).cgColor
            layer?.backgroundColor = nil
        case .solidLight:
            appearance = NSAppearance(named: .aqua)
            material = .hudWindow
            state = .inactive
            solidBackingView.isHidden = false
            solidBackingView.layer?.backgroundColor = NSColor(
                srgbRed: 0.96,
                green: 0.96,
                blue: 0.97,
                alpha: 0.94
            ).cgColor
            solidBackingView.layer?.borderWidth = 1
            solidBackingView.layer?.borderColor = NSColor.black.withAlphaComponent(0.08).cgColor
            layer?.backgroundColor = nil
        case .clear:
            appearance = NSAppearance(named: .darkAqua)
            material = .underWindowBackground
            state = .inactive
            solidBackingView.isHidden = true
            layer?.backgroundColor = NSColor.clear.cgColor
        }
    }

    private func applyTypographyAndLayout() {
        textLabel.font = .systemFont(ofSize: titleFontSize, weight: .semibold)
        textLabel.textColor = titleColor

        subtitleLabel.font = .systemFont(ofSize: subtitleFontSize, weight: .medium)
        subtitleLabel.textColor = subtitleColor
        subtitleLabel.isHidden = config.singleLine

        closeButton.font = .systemFont(ofSize: closeButtonFontSize, weight: .bold)
        closeButton.contentTintColor = closeButtonTint
        closeButton.isHidden = config.clickThrough

        NSLayoutConstraint.deactivate(dynamicConstraints)

        var constraints: [NSLayoutConstraint] = [
            textLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: leadingPadding),
            textLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -trailingPadding),
            textLabel.topAnchor.constraint(equalTo: topAnchor, constant: topPadding),

            closeButton.topAnchor.constraint(equalTo: topAnchor, constant: closeButtonOffset),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -closeButtonOffset),
            closeButton.widthAnchor.constraint(equalToConstant: closeButtonSize),
            closeButton.heightAnchor.constraint(equalToConstant: closeButtonSize)
        ]

        if config.singleLine {
            constraints.append(textLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -bottomPadding))
        } else {
            constraints.append(contentsOf: [
                subtitleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: leadingPadding),
                subtitleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -trailingPadding),
                subtitleLabel.topAnchor.constraint(equalTo: textLabel.bottomAnchor, constant: labelGap),
                subtitleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -bottomPadding)
            ])
        }

        dynamicConstraints = constraints
        NSLayoutConstraint.activate(constraints)
    }

    private func renderCurrentState() {
        switch displayState {
        case .idle:
            if config.singleLine {
                setTitle("No music playing")
            } else {
                setTitle("Cante")
                setSubtitle("No music playing")
            }
        case .loading(let title):
            let dots = String(repeating: ".", count: loadingStep)
            if config.singleLine {
                setTitle("Loading \(title)\(dots)")
            } else {
                setTitle(title)
                setSubtitle("Loading your lyrics" + dots)
            }
        case .lyric(let current, let next):
            setTitle(current.isEmpty ? " " : current)
            setSubtitle(next?.isEmpty == false ? next ?? " " : " ")
        case .notFound(let title):
            if config.singleLine {
                setTitle("No synced lyrics: \(title)")
            } else {
                setTitle(title)
                setSubtitle("No synced lyrics found")
            }
        }
    }

    private func setTitle(_ value: String) {
        let font = textLabel.font ?? .systemFont(ofSize: titleFontSize, weight: .semibold)
        if effectiveTextShadow {
            textLabel.attributedStringValue = makeAttributedString(value, font: font, color: titleColor)
        } else {
            textLabel.textColor = titleColor
            textLabel.stringValue = value
        }
    }

    private func setSubtitle(_ value: String) {
        guard !config.singleLine else {
            return
        }

        let font = subtitleLabel.font ?? .systemFont(ofSize: subtitleFontSize, weight: .medium)
        if effectiveTextShadow {
            subtitleLabel.attributedStringValue = makeAttributedString(value, font: font, color: subtitleColor)
        } else {
            subtitleLabel.textColor = subtitleColor
            subtitleLabel.stringValue = value
        }
    }

    private func makeAttributedString(_ value: String, font: NSFont, color: NSColor) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping

        return NSAttributedString(
            string: value,
            attributes: [
                .font: font,
                .foregroundColor: color,
                .shadow: textShadow(),
                .paragraphStyle: paragraph
            ]
        )
    }

    private func textShadow() -> NSShadow {
        let shadow = NSShadow()
        shadow.shadowColor = shadowColor
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.shadowBlurRadius = config.theme == .clear ? 6 : 4
        return shadow
    }

    @objc private func closeOverlay() {
        onCloseRequested?()
    }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    private func cancelDim() {
        dimTimer?.invalidate()
        dimTimer = nil

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            animator().alphaValue = 1
        }
    }

    private func dim() {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 1.2
            animator().alphaValue = 0.18
        }
    }

    private func advanceLoadingText() {
        loadingStep = (loadingStep + 1) % 4
        renderCurrentState()
    }
}
