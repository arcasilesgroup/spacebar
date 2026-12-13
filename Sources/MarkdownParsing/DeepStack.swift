import Foundation

/// Runs a piece of work on a stack of a size this code chooses.
///
/// swift-markdown converts cmark's events into its tree by recursion, so how deep a file may
/// nest is bounded by the stack it is parsed on. The caller's stack is not ours to choose — a
/// test runner and an extension thread can be an order of magnitude smaller than a main
/// thread — so the conversion takes a thread it sizes itself.
enum DeepStack {
  static func run<Value: Sendable>(_ work: @escaping @Sendable () -> Value) -> Value {
    let handover = Handover<Value>()
    let finished = DispatchSemaphore(value: 0)
    let thread = Thread {
      handover.value = work()
      finished.signal()
    }
    thread.stackSize = 8 << 20
    thread.start()
    finished.wait()
    return handover.value!
  }
}

/// Carries one value back from the working thread. The value is written before the semaphore
/// signals and read after it waits, so the handover is ordered and no lock is needed.
private final class Handover<Value>: @unchecked Sendable {
  var value: Value?
}
