// A small Swift file, enough of the language to colour.
import Foundation

/// Counts how often each word appears.
struct WordCounter {
  static let limit = 3

  func counts(in text: String) -> [String: Int] {
    text.split(separator: " ").reduce(into: [:]) { counts, word in
      counts[String(word).lowercased(), default: 0] += 1
    }
  }
}

@main
enum Words {
  static func main() {
    let counter = WordCounter()
    print(counter.counts(in: "the quick brown fox").count)
  }
}
