import AppKit
import SwiftUI
import Combine

// MARK: - App delegate

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let state = WakeState()
    private var statusItem: NSStatusItem!
    private var window: NSWindow?
    private var panel: MenuBarPanel!
    private var outsideClickMonitor: Any?
    private var lastPanelClose = Date.distantPast
    private var observer: AnyCancellable?

    // Right-click menu
    private let rightMenu = NSMenu()
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let lidItem = NSMenuItem(title: "Disable Sleep (ปิดฝาไม่หลับ)", action: #selector(toggleLid), keyEquivalent: "s")
    private let caffItem = NSMenuItem(title: "Keep Display Awake", action: #selector(toggleCaff), keyEquivalent: "d")

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusButtonClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        let view = NSHostingView(rootView: PopoverView(
            state: state,
            openMain: { [weak self] in self?.closePanel(); self?.showWindow() },
            quit: { NSApp.terminate(nil) }))
        panel = MenuBarPanel(content: view)
        panel.delegate = self

        buildRightMenu()

        observer = state.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async {
                self?.updateMenuBarIcon()
                self?.layoutPanel() // content height changes (e.g. error message)
            }
        }
        updateMenuBarIcon()
        // Started automatically at login → stay quietly in the menu bar; otherwise show the main window.
        if !launchedAsLoginItem { showWindow() }
    }

    private var launchedAsLoginItem: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == kAEOpenApplication
            && event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    // MARK: Status button

    @objc private func statusButtonClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            closePanel()
            showRightMenu()
        } else {
            if panel.isVisible {
                closePanel()
            } else if Date().timeIntervalSince(lastPanelClose) > 0.3 {
                // Clicking the icon makes the panel lose focus on mouse-down, which already
                // closed it; without this guard the mouse-up would immediately reopen it.
                openPanel()
            }
        }
    }

    private func openPanel() {
        state.refresh()
        layoutPanel()
        panel.makeKeyAndOrderFront(nil)
        statusItem.button?.highlight(true)
        // Close when the user clicks anywhere outside the app (other apps, desktop, menu bar)
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closePanel()
        }
    }

    private func closePanel() {
        if panel.isVisible { lastPanelClose = Date() }
        panel.orderOut(nil)
        statusItem.button?.highlight(false)
        if let m = outsideClickMonitor { NSEvent.removeMonitor(m); outsideClickMonitor = nil }
    }

    /// Size the panel to its SwiftUI content and pin it just under the status icon.
    private func layoutPanel() {
        guard let buttonWindow = statusItem.button?.window else { return }
        let size = panel.hosting.fittingSize
        let anchor = buttonWindow.frame // status icon frame in screen coordinates
        let screen = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        var x = anchor.minX
        x = min(x, screen.maxX - size.width - 8)
        x = max(x, screen.minX + 8)
        let y = anchor.minY - size.height - 4
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    // MARK: Right-click menu

    private func buildRightMenu() {
        rightMenu.delegate = self
        statusLine.isEnabled = false
        let open = NSMenuItem(title: "", action: #selector(openMainFromMenu), keyEquivalent: "o")
        open.attributedTitle = NSAttributedString(string: "เปิดหน้าหลัก WakeWake…",
                                                  attributes: [.font: NSFont.boldSystemFont(ofSize: 13)])
        open.image = NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil)
        lidItem.image = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)
        caffItem.image = NSImage(systemSymbolName: "display", accessibilityDescription: nil)
        let quit = NSMenuItem(title: "Quit WakeWake", action: #selector(quitApp), keyEquivalent: "q")
        for item in [open, lidItem, caffItem, quit] { item.target = self }

        rightMenu.addItem(statusLine)
        rightMenu.addItem(.separator())
        rightMenu.addItem(open)
        rightMenu.addItem(.separator())
        rightMenu.addItem(lidItem)
        rightMenu.addItem(caffItem)
        rightMenu.addItem(.separator())
        rightMenu.addItem(quit)
    }

    private func showRightMenu() {
        // Attach temporarily so the menu drops natively from the status item, then detach
        // so left-click goes back to the panel.
        statusItem.menu = rightMenu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    func menuWillOpen(_ menu: NSMenu) {
        state.refresh()
        lidItem.state = state.sleepDisabled ? .on : .off
        caffItem.state = state.caffeinateOn ? .on : .off
        switch (state.sleepDisabled, state.caffeinateOn) {
        case (true, true): statusLine.title = "สถานะ: ไม่หลับ + จอไม่ดับ"
        case (true, false): statusLine.title = "สถานะ: เครื่องไม่หลับ"
        case (false, true): statusLine.title = "สถานะ: จอไม่ดับ"
        default: statusLine.title = "สถานะ: ปกติ"
        }
    }

    @objc private func openMainFromMenu() { showWindow() }
    @objc private func toggleLid() { state.setSleepDisabled(!state.sleepDisabled) }
    @objc private func toggleCaff() { state.setCaffeinate(!state.caffeinateOn) }
    @objc private func quitApp() { NSApp.terminate(nil) }

    // MARK: Icon & main window

    private func updateMenuBarIcon() {
        let symbol: String
        switch (state.sleepDisabled, state.caffeinateOn) {
        case (true, true): symbol = "bolt.circle.fill"
        case (true, false): symbol = "bolt.fill"
        case (false, true): symbol = "cup.and.saucer.fill"
        default: symbol = "cup.and.saucer"
        }
        let img = NSImage(systemSymbolName: symbol, accessibilityDescription: "WakeWake")
        img?.isTemplate = true
        statusItem.button?.image = img
    }

    func showWindow() {
        state.refresh()
        if window == nil {
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable],
                             backing: .buffered, defer: false)
            w.title = "WakeWake"
            w.contentView = NSHostingView(rootView: ContentView(state: state))
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            window = w
        }
        NSApp.setActivationPolicy(.regular) // show in Dock / Cmd-Tab while the window is open
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // Clicking our own main window (not caught by the global monitor) also closes the panel
    func windowDidResignKey(_ notification: Notification) {
        if (notification.object as? NSWindow) === panel { closePanel() }
    }

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === window else { return }
        NSApp.setActivationPolicy(.accessory) // back to menu-bar only
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow(); return true
    }

    func applicationWillTerminate(_ notification: Notification) { state.stopCaffeinate() }
}
