import Foundation

/// One Quick Look preview extension as the system has it installed.
///
/// It is read from two places that answer different questions: `pluginkit` says whether the
/// extension is registered and enabled, and the extension's own `Info.plist` says which content
/// types it claims. Both are taken as data so the diagnosis can be tested against fixtures.
public struct InstalledExtension: Sendable, Equatable {
  public let bundleIdentifier: String
  public let version: String?
  public let path: String?
  public let isEnabled: Bool
  public let displayName: String
  public let contentTypes: Set<String>

  public init(
    bundleIdentifier: String,
    version: String? = nil,
    path: String? = nil,
    isEnabled: Bool,
    displayName: String,
    contentTypes: Set<String> = []
  ) {
    self.bundleIdentifier = bundleIdentifier
    self.version = version
    self.path = path
    self.isEnabled = isEnabled
    self.displayName = displayName
    self.contentTypes = contentTypes
  }

  /// The application that ships this extension is the one a person recognises: `QLMarkdown`,
  /// not the inner `Markdown QL Extension.appex`.
  public static func hostAppName(fromExtensionPath path: String?) -> String? {
    guard let path else { return nil }
    let components = URL(filePath: path).pathComponents
    guard let appIndex = components.firstIndex(where: { $0.hasSuffix(".app") }), appIndex > 0 else {
      return nil
    }
    return String(components[appIndex].dropLast(4))
  }
}

/// The `pluginkit` side of an installed preview extension: whether the system knows it and
/// whether it is switched on.
public struct PluginListEntry: Sendable, Equatable {
  public let bundleIdentifier: String
  public let version: String?
  public let path: String?
  public let isEnabled: Bool

  public init(
    bundleIdentifier: String, version: String? = nil, path: String? = nil, isEnabled: Bool
  ) {
    self.bundleIdentifier = bundleIdentifier
    self.version = version
    self.path = path
    self.isEnabled = isEnabled
  }
}

/// Reads the table `pluginkit -m -p com.apple.quicklook.preview -v` prints.
///
/// A line looks like `+    org.sbarex.QLMarkdown.QLExtension(1.5.7)<tab>UUID<tab>date<tab>path`.
/// The leading `+` marks an enabled extension and `-` a disabled one; a system extension carries
/// no sign at all and is enabled. The layout is the tool's output, not a private format.
public enum PluginKitOutput {
  public static func parse(_ output: String) -> [PluginListEntry] {
    output.split(whereSeparator: \.isNewline).compactMap(parseLine)
  }

  private static func parseLine(_ line: Substring) -> PluginListEntry? {
    var rest = line
    var isEnabled = true
    if rest.hasPrefix("+") {
      rest = rest.dropFirst()
    } else if rest.hasPrefix("-") {
      isEnabled = false
      rest = rest.dropFirst()
    }
    rest = rest.drop(while: { $0 == " " || $0 == "\t" })

    let fields = rest.split(separator: "\t", omittingEmptySubsequences: false)
    guard let first = fields.first else { return nil }
    let header = first.trimmingCharacters(in: .whitespaces)
    guard !header.isEmpty, let (bundleIdentifier, version) = identifier(from: header) else {
      return nil
    }
    var path: String?
    if fields.count > 1, let last = fields.last {
      let trimmed = last.trimmingCharacters(in: .whitespaces)
      path = trimmed.isEmpty ? nil : trimmed
    }
    return PluginListEntry(
      bundleIdentifier: bundleIdentifier, version: version, path: path, isEnabled: isEnabled)
  }

  /// `com.apple.Notes.QuickLookExtension(4.13)` becomes its identifier and its version.
  private static func identifier(from header: String) -> (String, String?)? {
    guard header.hasSuffix(")"), let open = header.lastIndex(of: "(") else {
      return header.contains("(") || header.contains(")") ? nil : (header, nil)
    }
    let identifier = String(header[..<open])
    let version = String(header[header.index(after: open)..<header.index(before: header.endIndex)])
    guard !identifier.isEmpty else { return nil }
    return (identifier, version.isEmpty ? nil : version)
  }
}

/// What an installed preview extension's own `Info.plist` says: the types it claims and the
/// name it goes by when it has no host application folder to take one from.
public enum ExtensionPlist {
  public static func contentTypes(atExtensionPath path: String) -> Set<String> {
    guard
      let attributes = extensionAttributes(atExtensionPath: path),
      let types = attributes["QLSupportedContentTypes"] as? [String]
    else { return [] }
    return Set(types)
  }

  public static func displayName(atExtensionPath path: String) -> String? {
    guard let plist = propertyList(atExtensionPath: path) else { return nil }
    return (plist["CFBundleDisplayName"] as? String) ?? (plist["CFBundleName"] as? String)
  }

  private static func extensionAttributes(atExtensionPath path: String) -> [String: Any]? {
    guard let plist = propertyList(atExtensionPath: path),
      let extensionInfo = plist["NSExtension"] as? [String: Any]
    else { return nil }
    return extensionInfo["NSExtensionAttributes"] as? [String: Any]
  }

  private static func propertyList(atExtensionPath path: String) -> [String: Any]? {
    let url = URL(filePath: path).appending(path: "Contents/Info.plist")
    guard let data = try? Data(contentsOf: url),
      let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
    else { return nil }
    return plist as? [String: Any]
  }
}
