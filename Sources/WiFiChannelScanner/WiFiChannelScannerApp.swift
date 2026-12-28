import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let hiddenMenuTitles: Set<String> = ["Edit", "View", "Window", "Windows", "Help"]
    private var menuObservers: [NSObjectProtocol] = []

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        installMenuObservers()
        hideUnusedMenus()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        hideUnusedMenus()
        DispatchQueue.main.async { [weak self] in
            self?.hideUnusedMenus()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        hideUnusedMenus()
    }

    func applicationDidUpdate(_ notification: Notification) {
        hideUnusedMenus()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    deinit {
        for observer in menuObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func installMenuObservers() {
        guard menuObservers.isEmpty else { return }
        let names: [Notification.Name] = [
            NSMenu.didAddItemNotification,
            NSMenu.didChangeItemNotification,
            NSMenu.didBeginTrackingNotification
        ]
        for name in names {
            let token = NotificationCenter.default.addObserver(
                forName: name,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let menu = notification.object as? NSMenu,
                      menu === NSApp.mainMenu else { return }
                self?.hideUnusedMenus()
            }
            menuObservers.append(token)
        }
    }

    private func hideUnusedMenus() {
        guard let mainMenu = NSApp.mainMenu else { return }
        for item in mainMenu.items {
            let title = item.title
            let subTitle = item.submenu?.title ?? ""
            if hiddenMenuTitles.contains(title) || hiddenMenuTitles.contains(subTitle) {
                if !item.isHidden {
                    item.isHidden = true
                }
            }
        }
        if NSApp.windowsMenu != nil {
            NSApp.windowsMenu = nil
        }
        if NSApp.helpMenu != nil {
            NSApp.helpMenu = nil
        }
    }
}

@main
struct WiFiChannelScannerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var scanner = WiFiScannerService()

    var body: some Scene {
        WindowGroup("Wi-Fi Channel Scanner") {
            ContentView(scanner: scanner)
        }
        .defaultSize(width: 1280, height: 840)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Wi-Fi Channel Scanner") {
                    let paragraphStyle = NSMutableParagraphStyle()
                    paragraphStyle.alignment = .center
                    let credits = NSAttributedString(
                        string: "Created by digitul",
                        attributes: [
                            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
                            .foregroundColor: NSColor.secondaryLabelColor,
                            .paragraphStyle: paragraphStyle
                        ]
                    )
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .credits: credits
                    ])
                }
            }
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .toolbar) {}
            CommandGroup(replacing: .sidebar) {}
            CommandGroup(replacing: .windowSize) {}
            CommandGroup(replacing: .windowList) {}
            CommandGroup(replacing: .windowArrangement) {}
            CommandGroup(replacing: .help) {}
        }
    }
}
