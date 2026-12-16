import Foundation
import Testing

/// What Finder, Spotlight and the Dock read from the host app: its display name, its short
/// bundle name and its icon. The icon lives as data in the asset catalog, so these tests read
/// the catalog rather than trusting a build that silently skipped it.
@Suite("App identity")
struct AppIdentityTests {
  private static let catalog = "HostApp/Assets.xcassets/AppIcon.appiconset"

  @Test("The app shows Arcasiles Spacebar while its bundle stays Spacebar")
  func theAppShowsItsDisplayNameAndKeepsItsBundleName() throws {
    let plist = try RepositoryRoot.propertyList(at: "HostApp/Info.plist")
    #expect(plist["CFBundleDisplayName"] as? String == "Arcasiles Spacebar")
    #expect(plist["CFBundleName"] as? String == "$(PRODUCT_NAME)")
  }

  @Test("The icon catalog holds all ten macOS renditions at the pixel size each name promises")
  func theIconCatalogIsComplete() throws {
    let catalogURL = RepositoryRoot.url.appending(path: Self.catalog)
    let contentsData = try Data(contentsOf: catalogURL.appending(path: "Contents.json"))
    let contents = try #require(
      try JSONSerialization.jsonObject(with: contentsData) as? [String: Any])
    let images = try #require(contents["images"] as? [[String: Any]])
    #expect(images.count == 10)

    var filenames: Set<String> = []
    for image in images {
      let filename = try #require(image["filename"] as? String)
      filenames.insert(filename)
      let size = try #require(image["size"] as? String)
      let scale = try #require(image["scale"] as? String)
      let points = try #require(Int(size.split(separator: "x").first ?? ""))
      let factor = try #require(Int(scale.dropLast()))
      let png = try Data(contentsOf: catalogURL.appending(path: filename))
      #expect(
        png.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        "\(filename) is not a PNG")
      let expected = points * factor
      #expect(pngDimension(png, at: 16) == expected, "\(filename) width is not \(expected)")
      #expect(pngDimension(png, at: 20) == expected, "\(filename) height is not \(expected)")
    }
    #expect(
      filenames == [
        "icon_16x16.png", "icon_16x16@2x.png", "icon_32x32.png", "icon_32x32@2x.png",
        "icon_128x128.png", "icon_128x128@2x.png", "icon_256x256.png", "icon_256x256@2x.png",
        "icon_512x512.png", "icon_512x512@2x.png",
      ])
  }

  @Test("The committed icon catalog is what the generator draws")
  func theIconCatalogMatchesTheGenerator() throws {
    let generated = FileManager.default.temporaryDirectory
      .appending(path: "AppIcon-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: generated) }
    let generator = RepositoryRoot.url.appending(
      path: "Tools/AppIcon/GenerateAppIcon.swift")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["swift", generator.path, generated.path]
    let output = Pipe()
    process.standardOutput = output
    process.standardError = output
    try process.run()
    process.waitUntilExit()
    let message =
      String(
        data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    #expect(
      process.terminationStatus == 0,
      "the icon generator failed: \(message)")

    let committed = RepositoryRoot.url.appending(path: Self.catalog)
    let generatedFiles = try Set(
      FileManager.default.contentsOfDirectory(atPath: generated.path))
    let committedFiles = try Set(
      FileManager.default.contentsOfDirectory(atPath: committed.path))
    #expect(generatedFiles == committedFiles)
    for filename in committedFiles {
      let drawn = try Data(contentsOf: generated.appending(path: filename))
      let shipped = try Data(contentsOf: committed.appending(path: filename))
      #expect(shipped == drawn, "\(filename) is not what the generator draws")
    }
  }

  /// The v0.1.0 zip shipped with no icon because `project.yml` listed no asset catalog and no
  /// `ASSETCATALOG_COMPILER_APPICON_NAME`: the source catalog was complete, the built bundle
  /// carried neither `AppIcon.icns` nor `Assets.car`, and macOS drew the generic application
  /// icon. Both workflows inspect the built app for those resources, `CFBundleIconName` and
  /// the display name; this test fails on the change that produced the regression, without an
  /// Xcode build to inspect.
  @Test("The HostApp target compiles its icon catalog, so the built bundle carries an icon")
  func theHostAppTargetCompilesTheIconCatalog() throws {
    let project = try RepositoryRoot.contents(of: "project.yml")
    let hostApp = try #require(
      targetBlock(named: "HostApp", in: project), "project.yml declares no HostApp target")
    #expect(
      hostApp.contains("path: HostApp/Assets.xcassets"),
      """
      the HostApp target lists no HostApp/Assets.xcassets: the bundle gets neither AppIcon.icns \
      nor Assets.car, and macOS draws the generic application icon
      """)
    #expect(
      hostApp.contains("ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon"),
      """
      the HostApp target names no app icon in ASSETCATALOG_COMPILER_APPICON_NAME, so no \
      CFBundleIconName: AppIcon reaches the built Info.plist
      """)
  }

  /// One target's block in `project.yml`: from its two-space name to the next two-space key
  /// that opens a mapping (the next target, or the scheme entry named after the same target).
  /// The suite has no YAML dependency, so the spec is read as text and only the two lines the
  /// test asserts on are matched.
  private func targetBlock(named name: String, in project: String) -> String? {
    let lines = project.split(separator: "\n", omittingEmptySubsequences: false)
    guard let start = lines.firstIndex(of: Substring("  \(name):")) else { return nil }
    let body = lines[(start + 1)...].prefix { line in
      !(line.hasPrefix("  ") && !line.hasPrefix("   ") && line.hasSuffix(":"))
    }
    return body.joined(separator: "\n")
  }

  /// The PNG's IHDR stores width then height as two big-endian 32-bit integers.
  private func pngDimension(_ png: Data, at offset: Int) -> Int {
    png[offset..<(offset + 4)].reduce(0) { ($0 << 8) | Int($1) }
  }
}
