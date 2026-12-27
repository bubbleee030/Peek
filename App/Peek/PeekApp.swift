import AppKit
import ServiceManagement
import SwiftUI

/// Peek's work happens in its Quick Look extension. This app exists to install
/// that extension and explain how to use it, and quits when its window closes.
@main
struct PeekApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("Peek", id: "main") { SetupView() }
            .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Peek 1 ran in the background and could start at login; Peek 2 doesn't.
        if SMAppService.mainApp.status == .enabled { try? SMAppService.mainApp.unregister() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

private struct SetupView: View {
    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 96, height: 96)
                    .accessibilityHidden(true)
                Text("See inside folders and archives").font(.title2.bold())
                Text("Select a folder or archive in Finder and press space.")
                    .foregroundStyle(.secondary)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Only seeing a big icon?").font(.headline)
                    Text("Turn on Peek under Login Items & Extensions → Quick Look.")
                        .foregroundStyle(.secondary)
                    Button("Open System Settings") { NSWorkspace.shared.open(Self.extensionSettings) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            }

            Text("Peek needs no privacy permissions and doesn’t run in the background. You can close this window.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(28)
        .frame(width: 420)
    }

    private static let extensionSettings =
        URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!
}
