import Foundation
import Testing

/// The brand is the one thing here that is not Apache-2.0, and a fork has to be able to leave
/// it behind: these tests read the repository as data so that the licence, the vector artwork
/// and the build's tolerance of both stay true. Plan §2.9.
@Suite("Brand assets")
struct BrandAssetTests {
  private static let folder = "Brand"

  @Test("The folder holds the brand's two logos, as vector artwork, and its own licence")
  func theFolderIsTheBrandAndItsLicence() throws {
    let names = try FileManager.default.contentsOfDirectory(atPath: brandPath)
      .filter { !$0.hasPrefix(".") }
    #expect(names.sorted() == ["LICENSE", "arcasiles-group-dark.pdf", "arcasiles-group-soft.pdf"])
  }

  @Test("The file the extension looks for is the file the folder holds, per appearance")
  func theLookupNamesTheFilesThatShip() throws {
    for variant in ["arcasiles-group-dark", "arcasiles-group-soft"] {
      let path = URL(filePath: brandPath).appending(path: "\(variant).pdf").path
      #expect(FileManager.default.fileExists(atPath: path), "\(variant).pdf is missing")
    }
  }

  @Test("Each logo is a PDF of vector paths: no embedded font, no bitmap")
  func theLogosAreVector() throws {
    for name in ["arcasiles-group-dark.pdf", "arcasiles-group-soft.pdf"] {
      let data = try Data(contentsOf: URL(filePath: brandPath).appending(path: name))
      #expect(data.starts(with: Array("%PDF".utf8)), "\(name) is not a PDF")
      #expect(data.count < 64 * 1024, "\(name) is \(data.count / 1024) KB, larger than a logo")
      for marker in ["/Image", "/DCTDecode", "/JPXDecode", "/Font"] {
        #expect(
          data.range(of: Data(marker.utf8)) == nil,
          "\(name) carries \(marker): the seal must scale without pixels")
      }
    }
  }

  @Test("The brand's licence says it is not the code's licence")
  func theBrandLicenceIsItsOwn() throws {
    let licence = try String(
      contentsOf: URL(filePath: brandPath).appending(path: "LICENSE"), encoding: .utf8)
    #expect(licence.contains("Arcasiles Group"))
    #expect(licence.lowercased().contains("not covered by the apache license"))
  }

  @Test("A reader of the licence files is told what covers the brand, and what a fork does")
  func theLicenceFilesExplainTheBrand() throws {
    let notice = try String(
      contentsOf: RepositoryRoot.url.appending(path: "NOTICE"), encoding: .utf8)
    #expect(notice.contains("Brand/"))
    #expect(notice.contains("Brand/LICENSE"))

    let trademarks = try String(
      contentsOf: RepositoryRoot.url.appending(path: "TRADEMARKS.md"), encoding: .utf8)
    #expect(trademarks.contains("Brand/"))
  }

  @Test("Removing the folder leaves a project that still generates and builds")
  func theBuildToleratesAFork() throws {
    let project = try String(
      contentsOf: RepositoryRoot.url.appending(path: "project.yml"), encoding: .utf8)
    let lines = project.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let declared = try #require(
      lines.firstIndex { $0.trimmingCharacters(in: .whitespaces) == "- path: Brand" },
      "project.yml does not declare the brand folder")
    let block = lines[declared...].prefix(4).joined(separator: "\n")
    #expect(
      block.contains("optional: true"),
      "the brand folder must be optional, or a fork without it cannot generate a project")
    #expect(block.contains("buildPhase: resources"))
  }

  private var brandPath: String {
    RepositoryRoot.url.appending(path: Self.folder).path(percentEncoded: false)
  }
}
