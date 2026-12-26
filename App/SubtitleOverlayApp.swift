import AppKit
import SwiftUI
import UniformTypeIdentifiers

@main
struct SubtitleOverlayApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        // The overlay is an AppKit panel owned by the delegate; SwiftUI has no equivalent window.
        Settings {
            StyleOptionsView().padding()
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { delegate.showOpenPanel() }
                    .keyboardShortcut("o")
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let player = SubtitlePlayer()
    private var panel: OverlayPanel?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let view = OverlayView(player: player, openFile: { [weak self] in self?.showOpenPanel() })
        let panel = OverlayPanel(content: view)
        panel.orderFrontRegardless()
        panel.makeKey()
        self.panel = panel

        // The overlay works while another app is active, so its colour picker has to as well.
        NSColorPanel.shared.hidesOnDeactivate = false
        NSColorPanel.shared.level = .statusBar

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.handleKey(event) ?? false } ? nil : event
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let url = urls.first { player.open(url) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel?.makeKeyAndOrderFront(nil)
        return false
    }

    func showOpenPanel() {
        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [UTType(filenameExtension: "srt") ?? .plainText]
        openPanel.allowsMultipleSelection = false
        NSApp.activate()
        // The overlay floats above ordinary windows, so the dialog has to go above the overlay.
        openPanel.level = .statusBar
        openPanel.begin { [weak self] response in
            guard response == .OK, let url = openPanel.url else { return }
            self?.player.open(url)
        }
    }

    /// Returns whether the event was used.
    private func handleKey(_ event: NSEvent) -> Bool {
        guard event.window === panel, player.isLoaded,
              event.modifierFlags.isDisjoint(with: [.command, .option, .control]) else { return false }
        let step: TimeInterval = event.modifierFlags.contains(.shift) ? 0.1 : 5
        switch event.specialKey {
        case .leftArrow?: player.skip(-step)
        case .rightArrow?: player.skip(step)
        case .upArrow?: player.previousCue()
        case .downArrow?: player.nextCue()
        default:
            guard event.charactersIgnoringModifiers == " " else { return false }
            if !event.isARepeat { player.togglePlayback() }
        }
        return true
    }
}

/// A borderless, see-through panel that stays above other apps (full-screen ones included) and
/// can be clicked without taking the focus away from them.
final class OverlayPanel: NSPanel {
    init(content: some View) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 190),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Set on the window, not the view, so the options popover is dark as well.
        appearance = NSAppearance(named: .darkAqua)
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        title = "Subtitle Overlay"
        minSize = NSSize(width: 460, height: 130)

        let hostingView = FirstMouseHostingView(rootView: content)
        // The user decides the window's size, not the content.
        hostingView.sizingOptions = []
        contentView = hostingView

        if let screen = NSScreen.main?.visibleFrame {
            setFrameOrigin(NSPoint(x: screen.midX - frame.width / 2, y: screen.minY + 60))
        }
        // Restores the last position and size, if there is one.
        setFrameAutosaveName("Overlay")
    }

    // Borderless windows refuse the keyboard by default.
    override var canBecomeKey: Bool { true }
}

/// Makes the first click on a button count even when another window has the focus.
private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
