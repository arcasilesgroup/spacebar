import PreviewCore
import SwiftUI

/// What the app shows today: that it is installed, and the two limits the previewer works
/// within. The onboarding diagnostic and the preferences arrive in F4.
struct HostView: View {
  private let budget = ReadBudget.standard

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Arcasiles Spacebar")
          .font(.title2.weight(.semibold))
        Text("Quick Look previews for code and Markdown, drawn natively.")
          .foregroundStyle(.secondary)
      }

      Divider()

      Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
        limit("Reads", budget.maximumBytes)
        limit("Colours", budget.highlightedBytes)
      }

      Text("Select a file in Finder and press the space bar.")
        .font(.callout)
        .foregroundStyle(.secondary)
    }
    .padding(24)
    .frame(width: 420, alignment: .leading)
  }

  private func limit(_ label: String, _ bytes: Int) -> some View {
    GridRow {
      Text(label)
        .foregroundStyle(.secondary)
      Text(bytes.formatted(.byteCount(style: .file)))
        .monospacedDigit()
    }
  }
}

#Preview {
  HostView()
}
