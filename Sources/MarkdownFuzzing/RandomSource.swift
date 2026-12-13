import Foundation

/// A small deterministic source: the same seed always builds the same files.
public struct RandomSource {
  private var state: UInt64

  public init(seed: UInt64) {
    self.state = seed &+ 0x9E37_79B9_7F4A_7C15
  }

  public mutating func next() -> UInt64 {
    state ^= state << 13
    state ^= state >> 7
    state ^= state << 17
    return state
  }

  public mutating func int(below limit: Int) -> Int {
    guard limit > 0 else { return 0 }
    return Int(next() % UInt64(limit))
  }
}
