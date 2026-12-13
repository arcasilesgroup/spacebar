import Foundation
import PreviewRendering

/// Builds one random Markdown file: most drawn from the grammar, some a mutation of a real
/// document, because the interesting failures live between the two, and some nested far past
/// what any person writes, because that is where a parser runs out of stack.
public struct MarkdownGenerator {
  private var random: RandomSource
  public private(set) var bytesFuzzed = 0

  public init(seed: UInt64) {
    self.random = RandomSource(seed: seed)
  }

  /// One generated file, and the formula in it whose nesting was built on purpose, if any.
  public struct Sample {
    public let text: String
    public let formula: KnownFormula?

    init(text: String, formula: KnownFormula? = nil) {
      self.text = text
      self.formula = formula
    }
  }

  /// A formula and how many levels deep SwiftMath's parser recurses into it, known from how it
  /// was built rather than measured.
  public struct KnownFormula {
    public let latex: String
    public let depth: Int
  }

  public mutating func next() -> Sample {
    let sample: Sample
    switch random.int(below: 8) {
    case 0, 1: sample = Sample(text: mutatedCorpusDocument())
    case 2: sample = Sample(text: deeplyNestedDocument())
    case 3: sample = nestedFormulaSample()
    default: sample = Sample(text: generatedDocument())
    }
    bytesFuzzed += sample.text.utf8.count
    return sample
  }

  // MARK: - Generated from the grammar

  private mutating func generatedDocument() -> String {
    let blockCount = random.int(below: 14)
    return (0..<blockCount).map { _ in randomBlock(depth: 0) }.joined(separator: "\n\n")
  }

  private mutating func randomBlock(depth: Int) -> String {
    switch random.int(below: depth > 3 ? 6 : 11) {
    case 0:
      return "#" + String(repeating: "#", count: random.int(below: 6)) + " "
        + randomInline()
    case 1, 2: return randomInline() + "\n" + randomInline()
    case 3: return randomList(depth: depth)
    case 4: return randomCodeFence()
    case 5: return randomTable()
    case 6: return randomFrontMatterBlock()
    case 7: return "> " + randomInline() + (depth > 2 ? "" : "\n> " + randomBlock(depth: depth + 1))
    case 8: return ["---", "***", "___"][random.int(below: 3)]
    case 9: return randomHTMLBlock()
    default: return "$$\n" + randomLatex() + "\n$$"
    }
  }

  private mutating func randomInline() -> String {
    let pieces = 1 + random.int(below: 6)
    return (0..<pieces).map { _ in randomInlinePiece() }.joined(separator: " ")
  }

  /// One inline fragment: styled text, a lookup a person would write, or markup a file might
  /// smuggle in. The three kinds are separate so each stays one line and one idea.
  private mutating func randomInlinePiece() -> String {
    switch random.int(below: 3) {
    case 0: return randomStyledWord()
    case 1: return randomReference()
    default: return randomRawMarkup()
    }
  }

  private mutating func randomStyledWord() -> String {
    let wrappers = ["*", "**", "~~", "`"]
    let wrapper = wrappers[random.int(below: wrappers.count)]
    return wrapper + randomWord() + wrapper
  }

  private mutating func randomReference() -> String {
    switch random.int(below: 4) {
    case 0: return "[\(randomWord())](https://example.test/\(randomWord()))"
    case 1: return "![\(randomWord())](\(randomWord()).png)"
    case 2: return "https://example.test/\(randomWord())"
    default: return randomWord() + "\\*" + randomWord()
    }
  }

  private mutating func randomRawMarkup() -> String {
    switch random.int(below: 3) {
    case 0: return "<span class=\"\(randomWord())\">\(randomWord())</span>"
    case 1: return "<script>alert('\(randomWord())')</script>"
    default: return "<img src=\"https://example.test/\(randomWord()).png\">"
    }
  }

  private mutating func randomList(depth: Int) -> String {
    let itemCount = 1 + random.int(below: 5)
    let isOrdered = random.int(below: 2) == 0
    let isTask = random.int(below: 4) == 0
    return (0..<itemCount).map { index in
      let marker = isOrdered ? "\(index + 1). " : "- "
      let checkbox = isTask ? (random.int(below: 2) == 0 ? "[x] " : "[ ] ") : ""
      let nested = random.int(below: 3) == 0 && depth < 4 ? "\n" + randomList(depth: depth + 1) : ""
      return marker + checkbox + randomInline() + nested
    }.joined(separator: "\n")
  }

  private mutating func randomCodeFence() -> String {
    let language = ["swift", "mermaid", "math", "html", "python", ""][random.int(below: 6)]
    let codeLines = [
      "let x = 1", "graph TD; A-->B", "\\frac{1}{2}", "≈ ∑ ƒ", "<div>&amp;</div>", "\t",
    ]
    let body = (0..<(1 + random.int(below: 6))).map { _ in
      codeLines[random.int(below: codeLines.count)]
    }.joined(separator: "\n")
    let fence = ["```", "~~~", "````"][random.int(below: 3)]
    return fence + language + "\n" + body + "\n" + fence
  }

  private mutating func randomTable() -> String {
    let columns = 1 + random.int(below: 4)
    let alignments = (0..<columns).map { _ in
      [":---", ":--:", "---:", "---"][random.int(below: 4)]
    }
    let header = "| " + (0..<columns).map { _ in randomWord() }.joined(separator: " | ") + " |"
    let divider = "| " + alignments.joined(separator: " | ") + " |"
    let rows = (0..<(1 + random.int(below: 4))).map { _ in
      "| " + (0..<columns).map { _ in randomInlinePiece() }.joined(separator: " | ") + " |"
    }
    return ([header, divider] + rows).joined(separator: "\n")
  }

  private mutating func randomFrontMatterBlock() -> String {
    let fieldCount = 1 + random.int(below: 5)
    let lines = (0..<fieldCount).map { _ -> String in
      let styles = [
        "title: \"\(randomWord())\"", "tags:\n  - \(randomWord())\n  - \(randomWord())",
        "draft: false", "nested:\n  key: value", "weird: \(randomWord()): \(randomWord())",
      ]
      return styles[random.int(below: styles.count)]
    }
    return "---\n" + lines.joined(separator: "\n") + "\n---"
  }

  private mutating func randomHTMLBlock() -> String {
    [
      "<div>\(randomWord())</div>", "<table><tr><td>x</td></tr></table>",
      "<script>document.write('x')</script>", "<!-- \(randomWord()) -->",
    ][random.int(below: 4)]
  }

  private mutating func randomLatex() -> String {
    [
      "e^{i\\pi}+1=0", "\\frac{a}{b}", "\\sqrt{x^2+y^2}", "\\int_0^1 x\\,dx",
      "\\begin{matrix}a&b\\\\c&d\\end{matrix}", "\\unknowncommand{x}",
    ][random.int(below: 6)]
  }

  private mutating func randomWord() -> String {
    let alphabet = Array("abcXYZ0123_.-é日本\u{1F600}")
    return String(
      (0..<(1 + random.int(below: 10))).map { _ in alphabet[random.int(below: alphabet.count)] })
  }

  // MARK: - Nested past any limit

  /// One container or inline opener repeated thousands of times, in every spelling CommonMark
  /// accepts for it: behind indentation, after a CRLF line, as an ordered marker, after a tab.
  private mutating func deeplyNestedDocument() -> String {
    let levels = 1 + random.int(below: 3000)
    let lineBreak = random.int(below: 2) == 0 ? "\n" : "\r\n"
    let prefix = random.int(below: 2) == 0 ? "" : "x" + lineBreak
    if random.int(below: 3) == 0 {
      let delimiters = ["*", "_", "~~", "**"]
      let delimiter = delimiters[random.int(below: delimiters.count)]
      let run = String(repeating: delimiter, count: levels)
      return prefix + "x " + run + randomWord() + run
    }
    let openers = [">", " >", "> ", "- ", "-\t", "* ", "+ ", "1. ", "9) ", "- > ", "1.\t> "]
    let opener = openers[random.int(below: openers.count)]
    return prefix + " " + String(repeating: opener, count: levels) + randomWord()
  }

  private struct FormulaShape {
    let opener: String
    let tail: String
    let levelsPerOpener: Int
    let extraLevels: Int

    init(_ opener: String, _ tail: String, _ levelsPerOpener: Int, _ extraLevels: Int) {
      self.opener = opener
      self.tail = tail
      self.levelsPerOpener = levelsPerOpener
      self.extraLevels = extraLevels
    }
  }

  /// Openers whose depth is read off SwiftMath's parser, which calls itself once for a group,
  /// an argument, a `\sqrt[` degree, a `\left`, a `\begin`, an `\over` and the cell of a table
  /// it opens around `&` or `\\\\`, and twice for a script with its group: one shape for every
  /// kind of nesting the typesetter's bound has to count, beside shapes that only look deep.
  private static let formulaShapes: [FormulaShape] = [
    FormulaShape("{", "x", 1, 0),
    FormulaShape("{]", "x", 1, 0),
    FormulaShape("\\frac", "x", 1, 0),
    FormulaShape("\\frac{a}", "x", 1, 1),
    FormulaShape("\\frac a", "x", 1, 0),
    FormulaShape("\\sqrt", "x", 1, 0),
    FormulaShape("\\sqrt[", "x", 1, 0),
    FormulaShape("\\left(", "x", 1, 0),
    FormulaShape("\\begin{matrix}", "x", 1, 0),
    FormulaShape("a\\over ", "x", 1, 0),
    FormulaShape("x^{", "x", 2, 0),
    FormulaShape("x_{", "x", 2, 0),
    FormulaShape("{", "a&x", 1, 1),
    FormulaShape("\\sqrt[", "a\\\\x", 1, 1),
    FormulaShape("\\left(\\right]", "x", 0, 1),
    FormulaShape("\\frac{a}{b}+", "x", 0, 2),
    FormulaShape("x^2+", "x", 0, 1),
    FormulaShape("\\alpha+", "x", 0, 0),
    FormulaShape("a&", "x", 0, 1),
    FormulaShape("a\\\\", "x", 0, 1),
  ]

  /// A formula as deep as twice the typesetter's limit, or wide and shallow, inside a `math`
  /// fence or a `$$` paragraph, with the depth it was built to.
  private mutating func nestedFormulaSample() -> Sample {
    let shape = Self.formulaShapes[random.int(below: Self.formulaShapes.count)]
    let levels = 1 + random.int(below: 2 * MathTypesetter.maximumNesting)
    let latex = String(repeating: shape.opener, count: levels) + shape.tail
    let depth = levels * shape.levelsPerOpener + shape.extraLevels
    let lineBreak = random.int(below: 2) == 0 ? "\n" : "\r\n"
    let text =
      random.int(below: 2) == 0
      ? "```math" + lineBreak + latex + lineBreak + "```"
      : "$$" + latex + "$$"
    return Sample(text: text, formula: KnownFormula(latex: latex, depth: depth))
  }

  // MARK: - Mutated real documents

  private static let corpus = [
    "# Title\n\nSome *text* with `code` and a [link](https://example.test).\n\n- one\n- two\n  - three\n",
    "---\ntitle: test\n---\n\n| a | b |\n|:--|--:|\n| 1 | 2 |\n",
    "> quote\n> > nested\n\n```swift\nlet x = 1\n```\n\n$$x^2$$\n",
    "<div>\nhtml block\n</div>\n\n1. first\n2. second\n",
  ]

  private mutating func mutatedCorpusDocument() -> String {
    var characters = Array(Self.corpus[random.int(below: Self.corpus.count)])
    let mutations = 1 + random.int(below: 24)
    for _ in 0..<mutations {
      switch random.int(below: 4) {
      case 0 where !characters.isEmpty:
        characters.remove(at: random.int(below: characters.count))
      case 1:
        characters.insert(randomMutationCharacter(), at: random.int(below: characters.count + 1))
      case 2 where !characters.isEmpty:
        characters[random.int(below: characters.count)] = randomMutationCharacter()
      default:
        let chunk = (0..<(1 + random.int(below: 12))).map { _ in randomMutationCharacter() }
        characters.insert(contentsOf: chunk, at: random.int(below: characters.count + 1))
      }
    }
    return String(characters)
  }

  private mutating func randomMutationCharacter() -> Character {
    let specials = Array("#*`~[](){}<>|:-+!\\\"'$&_;., \t\n\r\0\u{7F}\u{FEFF}\u{202E}")
    return random.int(below: 3) == 0
      ? specials[random.int(below: specials.count)]
      : Character(Unicode.Scalar(UInt32(random.int(below: 0x2FFF))) ?? "a")
  }
}
