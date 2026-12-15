import Foundation

/// The `pluginkit` commands the onboarding offers as one-step fixes.
public enum PluginKitAction {
  public static let executablePath = "/usr/bin/pluginkit"

  /// The table of every installed Quick Look preview extension.
  public static let list = ["-m", "-p", QuickLookExtensions.extensionPointIdentifier, "-v"]

  public static func enable(bundleIdentifier: String) -> [String] {
    ["-e", "use", "-i", bundleIdentifier]
  }

  public static func disable(bundleIdentifier: String) -> [String] {
    ["-e", "ignore", "-i", bundleIdentifier]
  }

  /// Registers an extension bundle the system has not seen yet.
  public static func register(extensionPath: String) -> [String] {
    ["-a", extensionPath]
  }
}

/// The system's Quick Look preview extensions, as `pluginkit` lists them.
public enum QuickLookExtensions {
  public static let extensionPointIdentifier = "com.apple.quicklook.preview"

  /// Every installed preview extension, with the content types it claims read from its bundle.
  public static func installed() -> [InstalledExtension] {
    guard let output = run(PluginKitAction.list) else { return [] }
    return PluginKitOutput.parse(output).map(installedExtension(from:))
  }

  /// One listed extension with the facts that live in its own `Info.plist`.
  public static func installedExtension(from entry: PluginListEntry) -> InstalledExtension {
    let displayName =
      InstalledExtension.hostAppName(fromExtensionPath: entry.path)
      ?? entry.path.flatMap(ExtensionPlist.displayName(atExtensionPath:))
      ?? entry.bundleIdentifier
    let contentTypes = entry.path.map(ExtensionPlist.contentTypes(atExtensionPath:)) ?? []
    return InstalledExtension(
      bundleIdentifier: entry.bundleIdentifier,
      version: entry.version,
      path: entry.path,
      isEnabled: entry.isEnabled,
      displayName: displayName,
      contentTypes: contentTypes)
  }

  /// Runs `pluginkit` and returns its standard output, or nil when the tool cannot be run or
  /// exits non-zero.
  @discardableResult
  public static func run(_ arguments: [String]) -> String? {
    run(arguments, executablePath: PluginKitAction.executablePath)
  }

  @discardableResult
  static func run(_ arguments: [String], executablePath: String) -> String? {
    let process = Process()
    process.executableURL = URL(filePath: executablePath)
    process.arguments = arguments
    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    do {
      try process.run()
    } catch {
      return nil
    }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { return nil }
    return String(data: data, encoding: .utf8)
  }
}
