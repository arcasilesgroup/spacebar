import Foundation
import PreviewRendering

/// The brand's vector logos, read from the copy this bundle carries.
///
/// `Brand/` belongs to Arcasiles Group and is not Apache-2.0 (see NOTICE and
/// TRADEMARKS.md). It arrives as an optional resource of the extension, so a fork that removes
/// the folder builds the same app with an empty catalogue here, and every preview is drawn
/// without a seal.
enum BrandLogo {
  /// The logo each appearance paints, by the file's own name.
  static func pdfs(in bundle: Bundle) -> [SealLogoVariant: Data] {
    var catalogue: [SealLogoVariant: Data] = [:]
    for variant in SealLogoVariant.allCases {
      guard
        let url = bundle.url(
          forResource: variant.rawValue, withExtension: "pdf", subdirectory: "Brand"),
        let pdf = try? Data(contentsOf: url)
      else { continue }
      catalogue[variant] = pdf
    }
    return catalogue
  }
}
