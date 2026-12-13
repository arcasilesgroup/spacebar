import SwiftMath

/// How deep SwiftMath's parser would recurse into a formula, measured without running it.
///
/// The parser calls itself once for every group, script, command argument, `\left`, `\begin`,
/// optional `[…]` argument and `\over` it is inside of, and once for the cell of a table it opens
/// on its own around `&` or `\\`, which no `]`, `\right` or `\end` gets out of. This scanner keeps one frame for each
/// of those calls that would be open at each point of the source, of separate kinds, so a
/// closer only ends a frame it really closes and never one of another kind. Wherever it cannot
/// tell whether the parser would have returned, it keeps the frame open: the depth it reports
/// can be more than the parser reaches, never less.
struct FormulaNesting {
  private enum Frame: Equatable {
    case group
    case arguments(remaining: Int)
    case optionalArgument
    case leftRight
    case environment
    case denominator
    case implicitTable

    var isArguments: Bool {
      if case .arguments = self { return true }
      return false
    }
  }

  private enum Command {
    case symbol
    case arguments(Int)
    case optionalArgumentFirst
    case sizedDelimiter
    case left, right, begin, end, over, rowBreak
  }

  /// `\mathchoice` reads four, more than any other command, so an unknown command is taken to
  /// read that many.
  private static let mostArgumentsOfAnyCommand = 4

  private let characters: [Character]
  private var position = 0
  private var frames: [Frame] = []
  private var deepest = 0

  /// The most parser calls that would be open at once below the formula's own, counted up to
  /// one past `limit`: the scan stops there, so it never holds more than that many frames.
  static func deepestLevel(of latex: String, upTo limit: Int) -> Int {
    var nesting = FormulaNesting(characters: Array(latex))
    while nesting.deepest <= limit, let character = nesting.nextCharacter() {
      nesting.read(character)
      nesting.deepest = max(nesting.deepest, nesting.frames.count)
    }
    return nesting.deepest
  }

  private init(characters: [Character]) {
    self.characters = characters
  }

  private mutating func read(_ character: Character) {
    switch character {
    case "{": frames.append(.group)
    case "}" where frames.last == .implicitTable: frames.removeLast()
    case "}": close(.group, passing: { $0.isArguments || $0 == .denominator })
    case "^", "_":
      endPendingArguments()
      frames.append(.arguments(remaining: 1))
    case "&":
      endPendingArguments()
      openImplicitTable()
    case "]" where frames.last == .optionalArgument:
      frames.removeLast()
      frames.append(.arguments(remaining: 1))
    case "\\": readCommand(named: nextCommandName())
    default:
      if MTMathAtomFactory.atom(forCharacter: character) != nil { completeAtom() }
    }
  }

  private mutating func readCommand(named name: String) {
    switch Self.command(named: name) {
    case .symbol: completeAtom()
    case .arguments(let count): frames.append(.arguments(remaining: count))
    case .optionalArgumentFirst: openOptionalOrRequiredArgument()
    case .sizedDelimiter:
      skipDelimiter()
      completeAtom()
    case .left:
      skipDelimiter()
      frames.append(.leftRight)
    case .right:
      skipDelimiter()
      close(.leftRight, passing: { $0 == .denominator })
    case .begin:
      skipEnvironmentName()
      frames.append(.environment)
    case .end:
      skipEnvironmentName()
      close(.environment, passing: { $0 == .denominator })
    case .over: frames.append(.denominator)
    case .rowBreak: openImplicitTable()
    }
  }

  private mutating func openOptionalOrRequiredArgument() {
    guard peekCharacter() == "[" else {
      frames.append(.arguments(remaining: 1))
      return
    }
    position += 1
    frames.append(.optionalArgument)
  }

  private static func command(named name: String) -> Command {
    structuralCommand(named: name) ?? catalogueCommand(named: name)
  }

  /// The commands whose shape SwiftMath's parser hard-codes rather than looks up.
  private static func structuralCommand(named name: String) -> Command? {
    switch name {
    case "left", "mleft": return .left
    case "right", "mright": return .right
    case "begin": return .begin
    case "end": return .end
    case "over", "atop", "choose", "brack", "brace": return .over
    case "\\", "cr": return .rowBreak
    case "sqrt": return .optionalArgumentFirst
    case "frac", "cfrac", "dfrac", "tfrac", "binom", "tbinom", "dbinom", "braket", "overset",
      "underset", "stackrel", "color", "textcolor", "colorbox":
      return .arguments(2)
    case "operatorname", "operatorname*", "bra", "ket", "overline", "underline", "boxed":
      return .arguments(1)
    default: return nil
    }
  }

  /// Every other command, by the SwiftMath table it is listed in.
  private static func catalogueCommand(named name: String) -> Command {
    if MTExtensibleArrow(rawValue: name) != nil { return .optionalArgumentFirst }
    if MTMathListBuilder.delimiterSizeCommands[name] != nil { return .sizedDelimiter }
    if MTMathAtomFactory.fontStyleWithName(name) != nil
      || MTMathAtomFactory.accent(withName: name) != nil
      || MTMathListBuilder.atomClassCommands[name] != nil
    {
      return .arguments(1)
    }
    if MTMathAtomFactory.atom(forLatexSymbol: name) != nil { return .symbol }
    return .arguments(mostArgumentsOfAnyCommand)
  }

  /// One atom read: it fills the innermost pending argument, and a command whose last argument
  /// it was is itself an atom for the frame around it.
  private mutating func completeAtom() {
    while case .arguments(let remaining) = frames.last {
      frames.removeLast()
      if remaining > 1 {
        frames.append(.arguments(remaining: remaining - 1))
        return
      }
    }
  }

  /// Outside every table, `&` and `\\` make the parser open one around what it has read so far
  /// and read on in its cell; inside one they only start the next cell.
  private mutating func openImplicitTable() {
    guard !frames.contains(where: { $0 == .environment || $0 == .implicitTable }) else { return }
    frames.append(.implicitTable)
  }

  /// `^`, `_` and `&` end every argument being read without being consumed by it.
  private mutating func endPendingArguments() {
    while frames.last?.isArguments == true { frames.removeLast() }
  }

  /// Ends the innermost `kind` frame when only frames the same closer ends lie above it;
  /// otherwise the closer is ignored and every frame stays open.
  private mutating func close(_ kind: Frame, passing isEndedToo: (Frame) -> Bool) {
    guard let index = frames.lastIndex(where: { !isEndedToo($0) }), frames[index] == kind else {
      return
    }
    frames.removeSubrange(index...)
    completeAtom()
  }

  private mutating func nextCharacter() -> Character? {
    guard position < characters.count else { return nil }
    defer { position += 1 }
    return characters[position]
  }

  private func peekCharacter() -> Character? {
    position < characters.count ? characters[position] : nil
  }

  /// A command's name as the parser reads it: one of its single-character names, or a run of
  /// letters and asterisks.
  private mutating func nextCommandName() -> String {
    if let first = peekCharacter(), Self.singleCharacterCommands.contains(first) {
      position += 1
      return String(first)
    }
    var name = ""
    while let next = peekCharacter(), next.isLowercase || next.isUppercase || next == "*" {
      name.append(next)
      position += 1
    }
    return name
  }

  private static let singleCharacterCommands = Set("{}$#%&_| ,:>;!\\")

  /// Skips what the parser skips before a delimiter or a name: anything but printable ASCII.
  private mutating func skipSpaces() {
    while let next = peekCharacter(), !Self.isPrintableASCII(next) { position += 1 }
  }

  private static func isPrintableASCII(_ character: Character) -> Bool {
    printableASCII.contains(character.unicodeScalars.first?.value ?? 0)
  }

  private static let printableASCII: ClosedRange<UInt32> = 0x21...0x7E

  private mutating func skipDelimiter() {
    skipSpaces()
    guard let delimiter = nextCharacter(), delimiter == "\\" else { return }
    _ = nextCommandName()
  }

  private mutating func skipEnvironmentName() {
    skipSpaces()
    guard peekCharacter() == "{" else { return }
    while let next = nextCharacter(), next != "}" {}
  }
}
