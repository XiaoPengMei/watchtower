import AppKit
import SwiftUI
import WatchtowerCore

final class WatchtowerAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var settingsWindowController: NSWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configurePopover()
        configureStatusItem()
    }

    private func configurePopover() {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentSize = NSSize(width: 520, height: 680)
        popover.contentViewController = NSHostingController(rootView: ContentView(onOpenSettings: { [weak self] in
            self?.openSettingsWindow()
        }))
        self.popover = popover
    }

    private func configureStatusItem() {
        let settings = WatchtowerSettingsStore(storageRoot: WatchtowerAppStorage.injectedStorageRoot()).load().settings
        let item = NSStatusBar.system.statusItem(withLength: settings.menuBarDisplayMode == .iconWithIssueCount ? 52 : 36)
        guard let button = item.button else {
            statusItem = item
            return
        }

        button.image = WatchtowerStatusBarIcon.make(statusColor: .watchtowerGreen)
        button.imagePosition = settings.menuBarDisplayMode == .iconWithIssueCount ? .imageLeft : .imageOnly
        button.title = settings.menuBarDisplayMode == .iconWithIssueCount ? issueCountTitle() : ""
        button.toolTip = "Watchtower 会话监督器"
        button.action = #selector(togglePopover(_:))
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
    }

    private func issueCountTitle() -> String {
        let viewModel = WatchtowerDashboardViewModel.runtime()
        let issueCount = viewModel.sessions.filter { session in
            ["需要处理", "疑似卡住", "已卡住", "需要人工"].contains { session.statusLabel.contains($0) }
        }.count
        return issueCount > 0 ? "\(issueCount)" : "0"
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        guard let popover else { return }

        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func openSettingsWindow() {
        if let settingsWindowController {
            settingsWindowController.showWindow(nil)
            settingsWindowController.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let controller = NSHostingController(rootView: WatchtowerSettingsView())
        let window = NSWindow(contentViewController: controller)
        window.title = "Watchtower 设置"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 640, height: 760))
        window.isReleasedWhenClosed = false
        let windowController = NSWindowController(window: window)
        settingsWindowController = windowController
        windowController.showWindow(nil)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

private enum WatchtowerStatusBarIcon {
    static func make(statusColor: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 32, height: 18))
        image.lockFocus()
        defer {
            image.unlockFocus()
            image.isTemplate = false
        }

        let towerRect = NSRect(x: 2, y: 1, width: 18, height: 16)
        let symbol = NSImage(systemSymbolName: "tower.control", accessibilityDescription: "Watchtower")
        symbol?.withSymbolConfiguration(.init(pointSize: 15, weight: .semibold))?.draw(
            in: towerRect,
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )

        NSColor.labelColor.setFill()
        symbol?.withSymbolConfiguration(.init(pointSize: 15, weight: .semibold))?.draw(
            in: towerRect,
            from: .zero,
            operation: .sourceIn,
            fraction: 1
        )

        let dotRect = NSRect(x: 22, y: 5, width: 8, height: 8)
        statusColor.setFill()
        NSBezierPath(ovalIn: dotRect).fill()
        statusColor.withAlphaComponent(0.35).setStroke()
        let glow = NSBezierPath(ovalIn: dotRect.insetBy(dx: -2, dy: -2))
        glow.lineWidth = 2
        glow.stroke()

        return image
    }
}

private extension NSColor {
    static let watchtowerGreen = NSColor(calibratedRed: 0.260, green: 0.900, blue: 0.520, alpha: 1)
}
