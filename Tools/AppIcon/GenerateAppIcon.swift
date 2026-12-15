#!/usr/bin/env swift
// Draws the Arcasiles Spacebar app icon and writes every macOS icon size into the asset catalog.
// One vector drawing at every size keeps 16 px crisp and 1024 px smooth. Every colour is an
// Arcasiles palette token (amber #f9be4a and its ramp, ink #272727, paper #ffefd0) or a blend;
// the spacebar keycap and its amber smile carry the product and the brand.
// Usage: swift Tools/AppIcon/GenerateAppIcon.swift [output-directory]
// The default output is HostApp/Assets.xcassets/AppIcon.appiconset in this repository.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Colours (Arcasiles Brand Kit, design-tokens.json)

struct BrandColor {
  let red: CGFloat
  let green: CGFloat
  let blue: CGFloat
  let alpha: CGFloat

  init(_ hex: UInt32, alpha: CGFloat = 1) {
    red = CGFloat((hex >> 16) & 0xFF) / 255
    green = CGFloat((hex >> 8) & 0xFF) / 255
    blue = CGFloat(hex & 0xFF) / 255
    self.alpha = alpha
  }

  var cgColor: CGColor {
    CGColor(colorSpace: Self.colorSpace, components: [red, green, blue, alpha])!
  }

  func withAlpha(_ alpha: CGFloat) -> CGColor {
    CGColor(colorSpace: Self.colorSpace, components: [red, green, blue, alpha])!
  }

  /// Moves a token colour toward another, staying inside the palette's own hue.
  func blended(toward other: BrandColor, by amount: CGFloat) -> CGColor {
    CGColor(
      colorSpace: Self.colorSpace,
      components: [
        red + (other.red - red) * amount, green + (other.green - green) * amount,
        blue + (other.blue - blue) * amount, 1,
      ])!
  }

  static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
}

enum Brand {
  static let amber100 = BrandColor(0xFFEFD0)
  static let amber300 = BrandColor(0xFFDA9E)
  static let amber500 = BrandColor(0xF9BE4A)
  static let amber700 = BrandColor(0xBD8638)
  static let amber900 = BrandColor(0x8D5D27)
  static let ink = BrandColor(0x272727)
  static let white = BrandColor(0xFFFFFF)
  static let black = BrandColor(0x000000)
}

// MARK: - Canvas geometry (macOS icon grid: an 824 pt squircle on a 1024 pt canvas)

let canvasSize: CGFloat = 1024
let squircleRect = CGRect(x: 100, y: 100, width: 824, height: 824)

enum Keycap {
  static let base = CGRect(x: 142, y: 362, width: 740, height: 296)
  static let baseRadius: CGFloat = 76
  static let face = CGRect(x: 164, y: 380, width: 696, height: 234)
  static let faceRadius: CGFloat = 58
}

// MARK: - Paths

/// A superellipse with exponent 5 matches the macOS continuous-corner app icon shape.
func squirclePath(in rect: CGRect, exponent: CGFloat = 5, steps: Int = 360) -> CGPath {
  let center = CGPoint(x: rect.midX, y: rect.midY)
  let radius = rect.width / 2
  let path = CGMutablePath()
  for step in 0..<steps {
    let angle = 2 * .pi * CGFloat(step) / CGFloat(steps)
    let cosine = cos(angle)
    let sine = sin(angle)
    let pointX = center.x + radius * pow(abs(cosine), 2 / exponent) * (cosine < 0 ? -1 : 1)
    let pointY = center.y + radius * pow(abs(sine), 2 / exponent) * (sine < 0 ? -1 : 1)
    if step == 0 {
      path.move(to: CGPoint(x: pointX, y: pointY))
    } else {
      path.addLine(to: CGPoint(x: pointX, y: pointY))
    }
  }
  path.closeSubpath()
  return path
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
  CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// MARK: - Gradients and fills

typealias Stop = (color: CGColor, location: CGFloat)

func gradient(_ stops: [Stop]) -> CGGradient {
  CGGradient(
    colorsSpace: BrandColor.colorSpace,
    colors: stops.map(\.color) as CFArray,
    locations: stops.map(\.location))!
}

extension CGContext {
  func fill(_ path: CGPath, with color: CGColor) {
    addPath(path)
    setFillColor(color)
    fillPath()
  }

  func fill(_ path: CGPath, withLinear gradient: CGGradient, from start: CGPoint, to end: CGPoint) {
    saveGState()
    addPath(path)
    clip()
    drawLinearGradient(
      gradient, start: start, end: end,
      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    restoreGState()
  }

  func fill(
    _ path: CGPath, withRadial gradient: CGGradient, center: CGPoint, startRadius: CGFloat,
    endRadius: CGFloat
  ) {
    saveGState()
    addPath(path)
    clip()
    drawRadialGradient(
      gradient, startCenter: center, startRadius: startRadius, endCenter: center,
      endRadius: endRadius, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    restoreGState()
  }

  func stroke(_ path: CGPath, with color: CGColor, width: CGFloat) {
    addPath(path)
    setStrokeColor(color)
    setLineWidth(width)
    strokePath()
  }

  func stroke(
    _ path: CGPath, withLinear gradient: CGGradient, width: CGFloat, from start: CGPoint,
    to end: CGPoint
  ) {
    saveGState()
    addPath(path)
    replacePathWithStrokedPath()
    clip()
    drawLinearGradient(
      gradient, start: start, end: end,
      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    restoreGState()
  }

  /// Runs `draw` with a soft shadow under whatever it paints, then clears the shadow.
  /// Coordinates arrive in drawing space; Core Graphics reads the shadow in base space,
  /// so the flip negates y and the scale keeps blur proportional at every icon size.
  func withShadow(offset: CGSize, blur: CGFloat, color: CGColor, _ draw: () -> Void) {
    let scale = abs(ctm.a)
    saveGState()
    setShadow(
      offset: CGSize(width: offset.width * scale, height: -offset.height * scale),
      blur: blur * scale, color: color)
    draw()
    restoreGState()
  }
}

// MARK: - The icon

func drawIcon(in context: CGContext) {
  context.interpolationQuality = .high
  context.setShouldAntialias(true)
  let squircle = squirclePath(in: squircleRect)
  drawBackground(in: context, squircle: squircle)
  // Keep every layer inside the squircle: a shadow in the transparent margin breaks the icon grid.
  context.saveGState()
  context.addPath(squircle)
  context.clip()
  drawKeyPlate(in: context)
  drawKeycap(in: context)
  drawSmile(in: context)
  context.restoreGState()
  drawRim(in: context, squircle: squircle)
}

private func drawBackground(in context: CGContext, squircle: CGPath) {
  let rampTop = Brand.amber500.blended(toward: Brand.amber700, by: 0.10)
  let rampBottom = Brand.amber500.blended(toward: Brand.amber700, by: 0.28)
  context.fill(
    squircle,
    withLinear: gradient([
      (Brand.amber300.cgColor, 0.00), (Brand.amber500.cgColor, 0.30),
      (rampTop, 0.72), (rampBottom, 1.00),
    ]),
    from: CGPoint(x: 512, y: 100), to: CGPoint(x: 512, y: 924))
  context.fill(
    squircle,
    withRadial: gradient([
      (Brand.amber100.withAlpha(0.62), 0.00), (Brand.amber100.withAlpha(0.10), 0.45),
      (Brand.amber100.withAlpha(0.00), 1.00),
    ]),
    center: CGPoint(x: 100 + 0.27 * 824, y: 100 + 0.09 * 824),
    startRadius: 0, endRadius: 0.72 * 824)
  context.fill(
    squircle,
    withRadial: gradient([
      (Brand.amber900.withAlpha(0.30), 0.00), (Brand.amber900.withAlpha(0.05), 0.55),
      (Brand.amber900.withAlpha(0.00), 1.00),
    ]),
    center: CGPoint(x: 512, y: 100 + 0.99 * 824),
    startRadius: 0, endRadius: 0.82 * 824)
}

/// A barely visible recessed plate around the key: it seats the keycap in a keyboard.
private func drawKeyPlate(in context: CGContext) {
  let plate = roundedRectPath(CGRect(x: 124, y: 344, width: 776, height: 332), radius: 104)
  context.stroke(plate, with: Brand.amber700.withAlpha(0.22), width: 3)
  let highlight = roundedRectPath(CGRect(x: 127, y: 347, width: 770, height: 326), radius: 101)
  context.stroke(highlight, with: Brand.white.withAlpha(0.16), width: 2)
}

private func drawKeycap(in context: CGContext) {
  drawKeycapBase(in: context)
  drawKeycapFace(in: context)
}

private func drawKeycapBase(in context: CGContext) {
  let basePath = roundedRectPath(Keycap.base, radius: Keycap.baseRadius)
  // Core Graphics casts no shadow from a gradient fill, so a solid fill casts the shadow first.
  context.withShadow(
    offset: CGSize(width: 0, height: 38), blur: 96, color: Brand.amber900.withAlpha(0.42)
  ) {
    context.fill(basePath, with: Brand.ink.cgColor)
  }
  context.fill(
    basePath,
    withLinear: gradient([
      (Brand.ink.blended(toward: Brand.white, by: 0.04), 0.00),
      (Brand.ink.cgColor, 0.50),
      (Brand.ink.blended(toward: Brand.black, by: 0.18), 0.84),
      (Brand.ink.blended(toward: Brand.white, by: 0.06), 1.00),
    ]),
    from: CGPoint(x: 512, y: Keycap.base.minY), to: CGPoint(x: 512, y: Keycap.base.maxY))
  context.stroke(basePath, with: Brand.white.withAlpha(0.09), width: 2)
}

private func drawKeycapFace(in context: CGContext) {
  let facePath = roundedRectPath(Keycap.face, radius: Keycap.faceRadius)
  context.fill(
    facePath,
    withLinear: gradient([
      (Brand.ink.blended(toward: Brand.white, by: 0.10), 0.00),
      (Brand.ink.blended(toward: Brand.white, by: 0.05), 0.20),
      (Brand.ink.blended(toward: Brand.white, by: 0.01), 0.62),
      (Brand.ink.blended(toward: Brand.black, by: 0.10), 0.88),
      (Brand.ink.blended(toward: Brand.black, by: 0.16), 1.00),
    ]),
    from: CGPoint(x: 512, y: Keycap.face.minY), to: CGPoint(x: 512, y: Keycap.face.maxY))
  context.fill(
    facePath,
    withRadial: gradient([
      (Brand.white.withAlpha(0.09), 0.00), (Brand.white.withAlpha(0.02), 0.42),
      (Brand.black.withAlpha(0.04), 0.78), (Brand.black.withAlpha(0.14), 1.00),
    ]),
    center: CGPoint(x: Keycap.face.midX, y: Keycap.face.minY),
    startRadius: 0, endRadius: 0.95 * Keycap.face.height)
  context.saveGState()
  context.addPath(facePath)
  context.clip()
  context.stroke(
    facePath,
    withLinear: gradient([
      (Brand.white.withAlpha(0.36), 0.00), (Brand.white.withAlpha(0.09), 0.16),
      (Brand.white.withAlpha(0.00), 0.78), (Brand.white.withAlpha(0.07), 1.00),
    ]), width: 3,
    from: CGPoint(x: 512, y: Keycap.face.minY), to: CGPoint(x: 512, y: Keycap.face.maxY))
  context.restoreGState()
  let bevel = roundedRectPath(Keycap.face.insetBy(dx: 9, dy: 9), radius: Keycap.faceRadius - 8)
  context.stroke(bevel, with: Brand.black.withAlpha(0.20), width: 2)
  let lip = roundedRectPath(CGRect(x: 172, y: 626, width: 680, height: 3), radius: 1.5)
  context.fill(lip, with: Brand.white.withAlpha(0.10))
}

/// The brand's amber accent line, curved into a smile.
private func drawSmile(in context: CGContext) {
  let smile = CGMutablePath()
  smile.move(to: CGPoint(x: 434, y: 489))
  smile.addQuadCurve(to: CGPoint(x: 590, y: 489), control: CGPoint(x: 512, y: 551))
  context.withShadow(
    offset: CGSize(width: 0, height: 5), blur: 10, color: Brand.black.withAlpha(0.32)
  ) {
    context.addPath(smile)
    context.setStrokeColor(Brand.amber500.cgColor)
    context.setLineWidth(30)
    context.setLineCap(.round)
    context.strokePath()
  }
}

/// Rim light and inner shadow around the squircle, clipped inside the icon edge.
private func drawRim(in context: CGContext, squircle: CGPath) {
  context.saveGState()
  context.addPath(squircle)
  context.clip()
  context.stroke(
    squircle,
    withLinear: gradient([
      (Brand.white.withAlpha(0.72), 0.00), (Brand.white.withAlpha(0.16), 0.18),
      (Brand.white.withAlpha(0.00), 0.66), (Brand.black.withAlpha(0.20), 1.00),
    ]), width: 6,
    from: CGPoint(x: 512, y: 100), to: CGPoint(x: 512, y: 924))
  context.restoreGState()
}

// MARK: - Rasterising and the asset catalog

/// Draws the 1024 pt icon into a pixel-size bitmap with the origin at the top-left.
func renderIcon(pixelSize: Int) -> CGImage {
  let context = CGContext(
    data: nil, width: pixelSize, height: pixelSize, bitsPerComponent: 8, bytesPerRow: 0,
    space: BrandColor.colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let scale = CGFloat(pixelSize) / canvasSize
  context.translateBy(x: 0, y: CGFloat(pixelSize))
  context.scaleBy(x: scale, y: -scale)
  drawIcon(in: context)
  return context.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) throws {
  guard
    let destination = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil)
  else {
    throw CocoaError(.fileWriteUnknown)
  }
  CGImageDestinationAddImage(destination, image, nil)
  guard CGImageDestinationFinalize(destination) else {
    throw CocoaError(.fileWriteUnknown)
  }
}

struct IconSlot {
  let size: String
  let scale: String
  let pixels: Int

  var filename: String {
    scale == "1x" ? "icon_\(size).png" : "icon_\(size)@\(scale).png"
  }
}

let slots: [IconSlot] = [
  (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2),
].map { IconSlot(size: "\($0.0)x\($0.0)", scale: "\($0.1)x", pixels: $0.0 * $0.1) }

func contentsJSON() -> String {
  let images = slots.map { slot in
    """
        {
          "filename" : "\(slot.filename)",
          "idiom" : "mac",
          "scale" : "\(slot.scale)",
          "size" : "\(slot.size)"
        }
    """
  }.joined(separator: ",\n")
  return """
    {
      "images" : [
    \(images)
      ],
      "info" : { "author" : "xcode", "version" : 1 }
    }

    """
}

let repositoryRoot = URL(filePath: #filePath)
  .deletingLastPathComponent()
  .deletingLastPathComponent()
  .deletingLastPathComponent()
let outputDirectory =
  CommandLine.arguments.count > 1
  ? URL(filePath: CommandLine.arguments[1])
  : repositoryRoot.appending(path: "HostApp/Assets.xcassets/AppIcon.appiconset")

try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
for slot in slots {
  let image = renderIcon(pixelSize: slot.pixels)
  try writePNG(image, to: outputDirectory.appending(path: slot.filename))
}
try contentsJSON().write(
  to: outputDirectory.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
print("Wrote \(slots.count) icons and Contents.json to \(outputDirectory.path)")
