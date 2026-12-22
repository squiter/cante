import AppKit
import CanteCore
import Foundation

struct OverlayMessage: Decodable {
    let status: String?
    let current: String?
    let next: String?
    let track: String?
    let artist: String?
}

final class OverlayController: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var config = OverlayConfig.load(arguments: CommandLine.arguments)
    private var isOverlayVisible = false
    private var isHiddenByUser = false
    private lazy var lyricsView = LyricsView(frame: .zero, config: config)
    private var menuBarController: MenuBarController?
    private var settingsWindowController: SettingsWindowController?
    private let launchAgentManager = LaunchAgentManager()
    private let inputReader = StandardInputReader(
        logsLines: CommandLine.arguments.contains("--debug-stdin")
    )
    private let signalController = SignalController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        signalController.start()
        lyricsView.onCloseRequested = { [weak self] in
            self?.handleOverlayCloseButton()
        }
        syncLaunchAgentPath()
        createOverlayWindow()
        setupMenuBar()
        startReadingStandardInput()
    }

    func applicationWillTerminate(_ notification: Notification) {
        lyricsView.stopLoading()
        inputReader.stop()
        OverlayRuntimeControl.removePID()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func createOverlayWindow() {
        let visibleFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = LyricsView.preferredSize(for: config, availableWidth: visibleFrame.width)
        let origin = NSPoint(
            x: visibleFrame.midX - size.width / 2,
            y: visibleFrame.minY + 88
        )

        let window = NSWindow(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.contentView = lyricsView
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.ignoresMouseEvents = config.clickThrough
        window.isMovableByWindowBackground = true
        window.level = .screenSaver
        window.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        window.isReleasedWhenClosed = false

        self.window = window
    }

    private func setupMenuBar() {
        menuBarController = MenuBarController(
            callbacks: .init(
                isOverlayVisible: { [weak self] in self?.isOverlayVisible ?? false },
                currentConfig: { [weak self] in self?.config ?? .defaults },
                toggleOverlay: { [weak self] in self?.toggleOverlayVisibility() },
                centerHorizontally: { [weak self] in self?.centerOverlayHorizontally() },
                selectTheme: { [weak self] theme in
                    self?.updateConfig { $0.theme = theme }
                },
                selectSize: { [weak self] size in
                    self?.updateConfig(resizeWindow: true) { $0.size = size }
                },
                toggleSingleLine: { [weak self] in
                    self?.updateConfig(resizeWindow: true) { $0.singleLine.toggle() }
                },
                toggleTextShadow: { [weak self] in
                    self?.updateConfig { $0.textShadow.toggle() }
                },
                toggleClickThrough: { [weak self] in
                    self?.updateConfig { $0.clickThrough.toggle() }
                },
                clearCache: { [weak self] in self?.clearLyricsCache() },
                openSettings: { [weak self] in self?.openSettings() },
                quit: { NSApp.terminate(nil) }
            )
        )
    }

    private func handleOverlayCloseButton() {
        switch config.closeAction {
        case .hide:
            isHiddenByUser = true
            setOverlayVisible(false)
        case .quit:
            NSApp.terminate(nil)
        }
    }

    private func toggleOverlayVisibility() {
        let nextVisible = !isOverlayVisible
        isHiddenByUser = !nextVisible
        setOverlayVisible(nextVisible)
    }

    private func centerOverlayHorizontally() {
        guard let window else {
            return
        }

        let visibleFrame = window.screen?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var frame = window.frame
        frame.origin.x = round(visibleFrame.midX - frame.width / 2)
        window.setFrame(frame, display: true, animate: true)
    }

    private func setOverlayVisible(_ visible: Bool) {
        isOverlayVisible = visible
        if visible {
            window?.orderFrontRegardless()
        } else {
            window?.orderOut(nil)
        }
        menuBarController?.syncMenuState()
    }

    private func updateConfig(resizeWindow: Bool = false, _ mutate: (inout OverlayConfig) -> Void) {
        mutate(&config)
        lyricsView.applyConfig(config)
        window?.ignoresMouseEvents = config.clickThrough

        if resizeWindow {
            resizeOverlayWindowPreservingCenter()
        }

        do {
            try config.save()
        } catch {
            fputs("cante-overlay: failed to save config: \(error.localizedDescription)\n", stderr)
        }

        menuBarController?.syncMenuState()
        settingsWindowController?.refresh(config: config)
    }

    private func resizeOverlayWindowPreservingCenter() {
        guard let window else {
            return
        }

        let visibleFrame = window.screen?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let newSize = LyricsView.preferredSize(for: config, availableWidth: visibleFrame.width)
        let oldFrame = window.frame

        var newOrigin = NSPoint(
            x: oldFrame.midX - newSize.width / 2,
            y: oldFrame.midY - newSize.height / 2
        )

        newOrigin.x = min(
            max(newOrigin.x, visibleFrame.minX + 16),
            visibleFrame.maxX - newSize.width - 16
        )
        newOrigin.y = min(
            max(newOrigin.y, visibleFrame.minY + 16),
            visibleFrame.maxY - newSize.height - 16
        )

        window.setFrame(NSRect(origin: newOrigin, size: newSize), display: true, animate: true)
    }

    private func clearLyricsCache() {
        do {
            try LyricsClient.clearCache()
            fputs("cante-overlay: cleared lyrics cache\n", stderr)
        } catch {
            fputs("cante-overlay: failed to clear lyrics cache: \(error.localizedDescription)\n", stderr)
        }
    }

    private func syncLaunchAgentPath() {
        do {
            if try launchAgentManager.syncExecutablePathIfEnabled() {
                fputs("cante-overlay: updated LaunchAgent executable path\n", stderr)
            }
        } catch {
            fputs("cante-overlay: failed to sync LaunchAgent path: \(error.localizedDescription)\n", stderr)
        }
    }

    private func openSettings() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(
                config: config,
                launchAgentManager: launchAgentManager,
                onCloseActionChanged: { [weak self] closeAction in
                    self?.updateConfig { $0.closeAction = closeAction }
                }
            )
        }

        settingsWindowController?.showAndFocus(config: config)
    }

    private func startReadingStandardInput() {
        inputReader.start(
            onLine: { [weak self] line in
                DispatchQueue.main.async {
                    self?.updateOverlay(with: line)
                }
            },
            onEnd: {
                DispatchQueue.main.async {
                    NSApp.terminate(nil)
                }
            }
        )
    }

    private func updateOverlay(with line: String) {
        guard let data = line.data(using: .utf8),
              let message = try? JSONDecoder().decode(OverlayMessage.self, from: data) else {
            lyricsView.updateText(current: line, next: nil)
            showOverlayForActivePlayback()
            return
        }

        if message.status == "idle" {
            lyricsView.showIdle()
            if isOverlayVisible {
                setOverlayVisible(false)
            }
            return
        }

        if message.status == "loading" {
            lyricsView.startLoading(title: loadingTitle(for: message))
            showOverlayForActivePlayback()
            return
        }

        if message.status == "not_found" {
            lyricsView.showNotFound(title: loadingTitle(for: message))
            showOverlayForActivePlayback()
            return
        }

        lyricsView.updateText(current: message.current ?? "", next: message.next)
        showOverlayForActivePlayback()
    }

    private func showOverlayForActivePlayback() {
        guard !isHiddenByUser else {
            return
        }

        if !isOverlayVisible {
            setOverlayVisible(true)
        } else {
            window?.orderFrontRegardless()
        }
    }

    private func loadingTitle(for message: OverlayMessage) -> String {
        guard let track = message.track, !track.isEmpty else {
            return "Cante"
        }

        guard let artist = message.artist, !artist.isEmpty else {
            return track
        }

        return "\(artist) - \(track)"
    }
}

final class StandardInputReader {
    private let input = FileHandle.standardInput
    private let logsLines: Bool
    private var buffer = Data()

    init(logsLines: Bool = false) {
        self.logsLines = logsLines
    }

    func start(onLine: @escaping (String) -> Void, onEnd: @escaping () -> Void) {
        input.readabilityHandler = { [weak self] handle in
            guard let self else {
                return
            }

            let data = handle.availableData

            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                self.emitRemainingBuffer(onLine: onLine)
                onEnd()
                return
            }

            self.buffer.append(data)
            self.emitCompleteLines(onLine: onLine)
        }
    }

    func stop() {
        input.readabilityHandler = nil
    }

    private func emitCompleteLines(onLine: (String) -> Void) {
        while let newline = buffer.firstIndex(of: 10) {
            let lineData = buffer[..<newline]
            buffer.removeSubrange(...newline)
            emit(lineData, onLine: onLine)
        }
    }

    private func emitRemainingBuffer(onLine: (String) -> Void) {
        guard !buffer.isEmpty else {
            return
        }

        emit(buffer, onLine: onLine)
        buffer.removeAll()
    }

    private func emit(_ data: Data, onLine: (String) -> Void) {
        let line = String(decoding: data, as: UTF8.self)
            .trimmingCharacters(in: .newlines)

        if logsLines {
            fputs("cante-overlay stdin: \(line)\n", stderr)
        }

        onLine(line)
    }
}

final class SignalController {
    private var sources: [DispatchSourceSignal] = []

    func start() {
        observe(SIGINT)
        observe(SIGTERM)
    }

    private func observe(_ signalNumber: Int32) {
        signal(signalNumber, SIG_IGN)

        let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .main)
        source.setEventHandler {
            NSApp.terminate(nil)
        }
        source.resume()
        sources.append(source)
    }
}

enum OverlayRuntimeControl {
    private static let pidFileURL = URL(fileURLWithPath: "/tmp/cante-overlay.pid")

    static func stopRunningOverlay() {
        guard let contents = try? String(contentsOf: pidFileURL, encoding: .utf8),
              let pid = pid_t(contents.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            fputs("cante-overlay: no running overlay pid found\n", stderr)
            return
        }

        if kill(pid, SIGTERM) == 0 {
            removePID()
            fputs("cante-overlay: stopped overlay process \(pid)\n", stderr)
            return
        }

        if errno == ESRCH {
            removePID()
            fputs("cante-overlay: removed stale pid file for process \(pid)\n", stderr)
        } else {
            fputs("cante-overlay: failed to stop process \(pid): errno \(errno)\n", stderr)
        }
    }

    static func writePID() {
        let pid = ProcessInfo.processInfo.processIdentifier
        try? "\(pid)\n".write(to: pidFileURL, atomically: true, encoding: .utf8)
    }

    static func removePID() {
        try? FileManager.default.removeItem(at: pidFileURL)
    }
}

if CommandLine.arguments.contains("--stop") {
    OverlayRuntimeControl.stopRunningOverlay()
    exit(0)
}

let app = NSApplication.shared
let delegate = OverlayController()
app.delegate = delegate
OverlayRuntimeControl.writePID()
app.run()
