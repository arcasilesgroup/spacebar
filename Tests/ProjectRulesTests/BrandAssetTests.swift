import Foundation
import Testing

/// The brand is the one thing here that is not Apache-2.0: these tests read the repository as
/// data so that the folder keeps its licence beside it and its logos stay vector artwork.
/// Plan §2.9.
@Suite("Brand assets")
struct BrandAssetTests {
  private static let folder = "Brand"

  @Test("The folder holds the brand's two logos, as vector artwork, and its own licence")
  func theFolderIsTheBrandAndItsLicence() throws {
    let names = try FileManager.default.contentsOfDirectory(atPath: brandPath)
      .filter { !$0.hasPrefix(".") }
    #expect(names.sorted() == ["LICENSE", "arcasiles-group-dark.pdf", "arcasiles-group-soft.pdf"])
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

  private var brandPath: String {
    RepositoryRoot.url.appending(path: Self.folder).path(percentEncoded: false)
  }
}
