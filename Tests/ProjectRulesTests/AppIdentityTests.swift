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

    let project = try RepositoryRoot.contents(of: "project.yml")
    #expect(project.contains("PRODUCT_NAME: Spacebar"))
    #expect(project.contains("ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon"))
    #expect(project.contains("- path: HostApp/Assets.xcassets"))
    #expect(!project.contains("SpacebarApp"))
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

  @Test("The icon has a generator in the repository that writes the catalog")
  func theIconIsReproducible() throws {
    let generator = try RepositoryRoot.contents(of: "Tools/AppIcon/GenerateAppIcon.swift")
    #expect(generator.contains("HostApp/Assets.xcassets/AppIcon.appiconset"))
    // The brand palette the brief names: amber, ink and the amber ramp the icon shades with.
    for token in ["0xF9BE4A", "0x272727", "0xFFDA9E", "0xBD8638", "0x8D5D27"] {
      #expect(generator.contains(token), "the icon generator does not use brand token \(token)")
    }
  }

  /// The PNG's IHDR stores width then height as two big-endian 32-bit integers.
  private func pngDimension(_ png: Data, at offset: Int) -> Int {
    png[offset..<(offset + 4)].reduce(0) { ($0 << 8) | Int($1) }
  }
}
