import SwiftUI

@main
struct SpacebarApp: App {
  var body: some Scene {
    WindowGroup {
      HostView()
    }
    .windowResizability(.contentSize)
  }
}
