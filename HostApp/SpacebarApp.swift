import AppKit
import SwiftUI

@main
struct SpacebarApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

  var body: some Scene {
    WindowGroup {
      HostView()
    }
    .windowResizability(.contentSize)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("Open in Spacebar…") {
          PreviewWindowManager.shared.openFromPanel()
        }
        .keyboardShortcut("o", modifiers: [.command])
      }
    }
  }
}

/// The AppKit side of the app: files opened from Finder, the command line, a dropped file or the
/// Services menu, and the Services provider macOS calls when the service is invoked, launching
/// the app if it is closed. Closing the last window quits the app; the Quick Look extension is
/// a separate process and keeps previewing from Finder while the app is not running.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var serviceProvider: PreviewServiceProvider?

  func applicationWillFinishLaunching(_ notification: Notification) {
    // Installed before launch finishes so a service that launched the app finds the provider
    // ready when its message arrives.
    let provider = PreviewServiceProvider { urls in
      PreviewWindowManager.shared.open(urls)
    }
    serviceProvider = provider
    NSApp.servicesProvider = provider
    NSUpdateDynamicServices()
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    openCommandLineFiles()
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    PreviewWindowManager.shared.open(urls)
  }

  /// Once the extension is registered the app is only needed for onboarding, preferences and the
  /// files it opens in its own window. Closing the last window quits it instead of lingering in
  /// the Dock; opening a file or the app again brings it back.
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    true
  }

  /// `Spacebar path/to/file.ts` opens the file directly, the way `open -a Spacebar` does.
  private func openCommandLineFiles() {
    let urls = CommandLine.arguments.dropFirst()
      .filter { !$0.hasPrefix("-") }
      .map { URL(fileURLWithPath: $0).standardizedFileURL }
      .filter { FileManager.default.fileExists(atPath: $0.path) }
    guard !urls.isEmpty else { return }
    PreviewWindowManager.shared.open(Array(urls))
  }
}
