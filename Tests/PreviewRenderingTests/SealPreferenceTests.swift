import AppKit
import Foundation
import PreviewPreferences
import Testing

@testable import PreviewRendering

/// Plan §2.9 as F4 wires it: the signature is drawn while the shared preference says so, and a
/// preview with the preference off reserves no room and paints nothing.
@MainActor
@Suite("Signature preference", .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
struct SealPreferenceTests {
  private let suiteName = "group.com.arcasiles.spacebar.tests.\(UUID().uuidString)"

  @Test("Turning the preference off takes the seal's room away, and back on gives it back")
  func theSealFollowsTheSharedPreference() throws {
    let suite = try #require(UserDefaults(suiteName: suiteName))
    defer { suite.removePersistentDomain(forName: suiteName) }
    let preferences = PreviewPreferences(defaults: suite)
    let source = PreviewSignatureSource(brandFolder: TestRepository.brandFolder)

    let documentView = PreviewDocumentView(
      textInset: 22,
      signature: { source.signature(shown: preferences.showsSignature) })
    documentView.appearance = NSAppearance(named: .aqua) ?? .currentDrawing()
    documentView.show(
      RenderedPreview(text: NSAttributedString(string: "one line")), width: 400,
      horizontalInset: 0)
    documentView.layoutSubtreeIfNeeded()
    documentView.mountSignature()
    #expect(documentView.sealView.fittingHeight == PreviewSeal.signature.height)
    #expect(documentView.sealView.frame.height == PreviewSeal.signature.height)

    preferences.showsSignature = false
    documentView.refreshSignature()
    #expect(documentView.sealView.signature == nil)
    #expect(documentView.sealView.fittingHeight == 0)
    #expect(documentView.sealView.frame.height == 0)

    preferences.showsSignature = true
    documentView.refreshSignature()
    #expect(documentView.sealView.fittingHeight == PreviewSeal.signature.height)
    #expect(documentView.sealView.frame.height == PreviewSeal.signature.height)
  }
}
