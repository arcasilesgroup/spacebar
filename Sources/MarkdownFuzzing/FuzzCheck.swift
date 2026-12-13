import Foundation
import MarkdownParsing
import PreviewRendering

/// One input through the whole path, held to the promises a preview relies on.
///
/// The same check runs in the test suite for a moment and in `spacebar-fuzz` for as long as it
/// is asked to, so the ten-minute run and the CI run cannot drift apart.
public enum FuzzCheck {
  /// A failure the run found, named so it can be reproduced from the seed it was printed with.
  public struct Failure: Error, CustomStringConvertible {
    public let reason: String
    public let seed: UInt64
    public let iteration: Int
    public let input: String

    public var description: String {
      "\(reason) (seed \(seed), iteration \(iteration))"
    }
  }

  /// Runs `iterations` inputs and throws the first failure it finds.
  public static func run(iterations: Int, seed: UInt64) throws(Failure) {
    var generator = MarkdownGenerator(seed: seed)
    let parser = MarkdownParser()
    let renderer = PreviewRenderer()
    for iteration in 0..<iterations {
      // Every iteration builds attributed text and images, which AppKit keeps in the thread's
      // autorelease pool: a loop that never drains one grows by every document it has seen.
      let outcome: Failure? = autoreleasepool {
        check(
          generator.next(), iteration: iteration, seed: seed, parser: parser, renderer: renderer)
      }
      if let outcome { throw outcome }
    }
  }

  /// One input through the whole path, or the first broken promise it met.
  private static func check(
    _ sample: MarkdownGenerator.Sample, iteration: Int, seed: UInt64, parser: MarkdownParser,
    renderer: PreviewRenderer
  ) -> Failure? {
    let input = sample.text
    if let formula = sample.formula {
      let isAccepted = MathTypesetter.isWithinTypesettingBudget(formula.latex)
      guard isAccepted == (formula.depth <= MathTypesetter.maximumNesting) else {
        return Failure(
          reason:
            "a formula \(formula.depth) levels deep was \(isAccepted ? "accepted" : "refused")",
          seed: seed, iteration: iteration, input: input)
      }
    }
    let document = parser.parse(input)
    guard parser.parse(input) == document else {
      return Failure(
        reason: "parsing is not deterministic", seed: seed, iteration: iteration, input: input)
    }
    for width in [CGFloat(320), CGFloat(1024)] {
      let preview = renderer.render(.markdown(document), availableWidth: width)
      for decoration in preview.decorations {
        let end = decoration.range.location + decoration.range.length
        guard decoration.range.location >= 0, decoration.range.length >= 0,
          end <= preview.text.length
        else {
          return Failure(
            reason: "a decoration points outside the text", seed: seed, iteration: iteration,
            input: input)
        }
      }
      guard document.blocks.isEmpty || preview.text.length > 0 else {
        return Failure(
          reason: "a document with blocks rendered nothing", seed: seed, iteration: iteration,
          input: input)
      }
    }
    return nil
  }

}
