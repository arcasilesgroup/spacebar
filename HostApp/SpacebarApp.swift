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
/// Services menu, and the Services provider that must stay alive for the menu bar to see it.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var serviceProvider: PreviewServiceProvider?

  func applicationDidFinishLaunching(_ notification: Notification) {
    nameApplicationMenu()
    let provider = PreviewServiceProvider { urls in
      PreviewWindowManager.shared.open(urls)
    }
    serviceProvider = provider
    NSApp.servicesProvider = provider
    NSUpdateDynamicServices()
    openCommandLineFiles()
  }

  /// macOS titles the application menu from the executable name; the product shows its
  /// display name there too, so Finder, Spotlight, the Dock and the menu bar agree.
  private func nameApplicationMenu() {
    let displayName =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      ?? ProcessInfo.processInfo.processName
    NSApp.mainMenu?.items.first?.title = displayName
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    PreviewWindowManager.shared.open(urls)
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
