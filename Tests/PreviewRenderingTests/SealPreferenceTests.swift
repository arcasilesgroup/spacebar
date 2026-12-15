import AppKit
import Foundation
import PreviewPreferences
import Testing

@testable import PreviewRendering

/// Plan §2.9 as F4 wires it: the signature is shown at the bottom of the canvas while the
/// shared preference says so, and a preview with the preference off reserves no band and paints
/// nothing, handing those points back to the text.
@MainActor
@Suite("Signature preference", .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
struct SealPreferenceTests {
  private let suiteName = "com.arcasiles.spacebar.tests.\(UUID().uuidString)"

  @Test("Turning the preference off takes the seal's band away, and back on gives it back")
  func theSealFollowsTheSharedPreference() throws {
    let suite = try #require(UserDefaults(suiteName: suiteName))
    defer { suite.removePersistentDomain(forName: suiteName) }
    let preferences = PreviewPreferences(defaults: suite)
    let source = PreviewSignatureSource(brandFolder: TestRepository.brandFolder)

    let canvas = PreviewCanvasView(
      textInset: 22,
      signature: { source.signature(shown: preferences.showsSignature) })
    canvas.appearance = NSAppearance(named: .aqua) ?? .currentDrawing()
    canvas.frame = NSRect(x: 0, y: 0, width: 400, height: 320)
    canvas.show(.plainText("one line"), isTruncated: false)
    canvas.layoutSubtreeIfNeeded()
    canvas.mountSignature()

    let scrollView = try #require(canvas.textView.enclosingScrollView)
    #expect(canvas.sealView.fittingHeight == PreviewSeal.signature.height)
    #expect(canvas.sealView.frame.height == PreviewSeal.signature.height)
    #expect(canvas.sealView.frame.maxY == canvas.bounds.height)
    #expect(scrollView.frame.height == canvas.bounds.height - PreviewSeal.signature.height)

    preferences.showsSignature = false
    canvas.refreshSignature()
    #expect(canvas.sealView.signature == nil)
    #expect(canvas.sealView.fittingHeight == 0)
    #expect(canvas.sealView.frame.height == 0)
    #expect(
      scrollView.frame == canvas.bounds,
      "with no seal the text takes the whole canvas back")

    preferences.showsSignature = true
    canvas.refreshSignature()
    #expect(canvas.sealView.fittingHeight == PreviewSeal.signature.height)
    #expect(canvas.sealView.frame.height == PreviewSeal.signature.height)
    #expect(canvas.sealView.frame.maxY == canvas.bounds.height)
    #expect(scrollView.frame.height == canvas.bounds.height - PreviewSeal.signature.height)
  }
}
