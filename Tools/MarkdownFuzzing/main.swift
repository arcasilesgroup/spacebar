import Foundation
import MarkdownFuzzing

/// Feeds random Markdown to the parser and the renderer for as long as it is asked to.
///
/// Rule 6 of the product is that a file cannot take the preview down: whatever the bytes are,
/// the parser answers a document and the renderer answers text. This tool is how that claim is
/// tested — not with a fixed list of files, but with input nobody wrote on purpose.
///
///     swift run spacebar-fuzz --minutes 10
///
/// It exits 0 when the time is up and no invariant broke. A failure names the seed and the
/// iteration that produced it and writes the input to the temporary folder, so
/// `--seed <n>` beside the iteration count replays it.
@main
struct SpacebarFuzz {
  static func main() {
    let options = Options(arguments: Array(CommandLine.arguments.dropFirst()))
    let deadline = Date().addingTimeInterval(options.duration)
    let startedAt = Date()
    var iterations = 0

    while Date() < deadline {
      // Check in small batches so the loop can stop on time and still report progress.
      do {
        try FuzzCheck.run(iterations: 50, seed: options.seed + UInt64(iterations))
      } catch {
        print("FAIL \(error.description)")
        let path = FileManager.default.temporaryDirectory.appending(
          path: "spacebar-fuzz-\(options.seed + UInt64(iterations))-\(iterations).md")
        try? error.input.write(to: path, atomically: true, encoding: .utf8)
        print("input written to \(path.path)")
        exit(1)
      }
      iterations += 50
    }

    let seconds = Date().timeIntervalSince(startedAt)
    print(
      String(
        format: "OK seed=%llu iterations=%d seconds=%.1f", options.seed, iterations, seconds))
  }
}

/// The command line: a duration, a seed, and nothing else to remember.
private struct Options {
  let duration: TimeInterval
  let seed: UInt64

  init(arguments: [String]) {
    var duration: TimeInterval = 60
    var seed = UInt64(Date().timeIntervalSince1970)
    var iterator = arguments.makeIterator()
    while let argument = iterator.next() {
      switch argument {
      case "--minutes":
        duration = Double(iterator.next() ?? "").map { $0 * 60 } ?? duration
      case "--seconds":
        duration = Double(iterator.next() ?? "") ?? duration
      case "--seed":
        seed = UInt64(iterator.next() ?? "") ?? seed
      default:
        break
      }
    }
    self.duration = max(duration, 0.1)
    self.seed = seed
  }
}
