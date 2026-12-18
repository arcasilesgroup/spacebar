import AppKit
import ExtensionDiagnosis
import PreviewCore
import PreviewPreferences
import SwiftUI

/// The app's one window: whether Quick Look will preview with Spacebar and the one step to fix
/// it, the samples that show the engine, the signature setting, and how to reach a `.ts` file
/// Quick Look will never hand over.
struct HostView: View {
  @State private var diagnosis: ExtensionDiagnosis?
  @State private var showsSignature = PreviewPreferences.shared.showsSignature
  @State private var actionError: String?

  private let preferences = PreviewPreferences.shared
  private let budget = ReadBudget.standard

  private static let extensionSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!
  private static let keyboardSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      header
      statusSection
      preferencesSection
      finderSection
      footer
    }
    .padding(24)
    .frame(width: 560, alignment: .leading)
    .task { await refreshDiagnosis() }
  }

  // MARK: - Header

  private var header: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("Arcasiles Spacebar")
        .font(.title2.weight(.semibold))
      Text("Quick Look previews for code and Markdown, drawn natively.")
        .foregroundStyle(.secondary)
    }
  }

  // MARK: - Diagnosis

  private var statusSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: statusSymbol)
          .font(.title3)
          .foregroundStyle(statusColor)
        VStack(alignment: .leading, spacing: 3) {
          Text(statusTitle)
            .font(.headline)
          Text(statusDetail)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
      }

      if let diagnosis {
        statusActions(for: diagnosis)
      }

      if let actionError {
        Text(actionError)
          .font(.callout)
          .foregroundStyle(.orange)
      }

      Button("Check Again") {
        Task { await refreshDiagnosis() }
      }
      .controlSize(.small)
    }
    .padding(14)
    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary))
  }

  private var statusSymbol: String {
    switch diagnosis?.status {
    case .active: "checkmark.circle.fill"
    case .disabled, .covered: "exclamationmark.triangle.fill"
    case .notRegistered: "questionmark.circle.fill"
    case nil: "hourglass"
    }
  }

  private var statusColor: Color {
    switch diagnosis?.status {
    case .active: .green
    case .disabled, .covered, .notRegistered: .orange
    case nil: .secondary
    }
  }

  private var statusTitle: String {
    if let advice = diagnosis?.registrationAdvice {
      return advice.title
    }
    return switch diagnosis?.status {
    case .active: "Quick Look is ready"
    case .disabled: "The preview extension is turned off"
    case .notRegistered: "The preview extension is not registered yet"
    case .covered: "Another previewer covers your files"
    case nil: "Checking the preview extension…"
    }
  }

  private var statusDetail: String {
    if let advice = diagnosis?.registrationAdvice {
      return advice.detail
    }
    return switch diagnosis?.status {
    case .active:
      "Spacebar Preview answers the space bar for Markdown, code and configuration files."
    case .disabled:
      "macOS knows Spacebar Preview but has it switched off. Turn it on to preview from Finder."
    case .notRegistered:
      "Register the extension built into this app, then check again."
    case .covered(let competitors):
      "\(competitorNames(competitors)) also previews some of the same files, so Finder may open "
        + "it first. Turn it off to let Spacebar answer, or manage both in Settings."
    case nil:
      "Reading which preview extensions are installed."
    }
  }

  @ViewBuilder private func statusActions(for diagnosis: ExtensionDiagnosis) -> some View {
    switch diagnosis.status {
    case .active:
      EmptyView()
    case .disabled:
      HStack {
        Button("Turn On") {
          runPluginKit(
            PluginKitAction.enable(bundleIdentifier: ExtensionDiagnoser.ourBundleIdentifier))
        }
        openExtensionSettingsButton
      }
    case .notRegistered:
      HStack {
        if let extensionPath = embeddedExtensionPath {
          Button("Register Extension") {
            runPluginKit(PluginKitAction.register(extensionPath: extensionPath))
          }
        }
        if diagnosis.registrationAdvice?.suggestsCopyToApplications == true {
          Button("Show App in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
          }
        }
        openExtensionSettingsButton
      }
    case .covered(let competitors):
      VStack(alignment: .leading, spacing: 6) {
        ForEach(competitors) { competitor in
          Button("Turn Off \(competitor.name)") {
            runPluginKit(PluginKitAction.disable(bundleIdentifier: competitor.bundleIdentifier))
          }
        }
        openExtensionSettingsButton
      }
    }
  }

  private var openExtensionSettingsButton: some View {
    Button("Open Extension Settings") {
      NSWorkspace.shared.open(Self.extensionSettingsURL)
    }
  }

  private func competitorNames(_ competitors: [CompetingExtension]) -> String {
    competitors.map(\.name).joined(separator: ", ")
  }

  private var embeddedExtensionPath: String? {
    guard let url = Bundle.main.builtInPlugInsURL?.appending(path: "SpacebarPreview.appex"),
      FileManager.default.fileExists(atPath: url.path)
    else { return nil }
    return url.path
  }

  private func refreshDiagnosis() async {
    let appPath = Bundle.main.bundlePath
    let current = await Task.detached {
      ExtensionDiagnoser().diagnose(QuickLookExtensions.installed(), appPath: appPath)
    }.value
    diagnosis = current
    if current.status == .active {
      actionError = nil
    }
  }

  private func runPluginKit(_ arguments: [String]) {
    Task {
      let didApply = await Task.detached {
        QuickLookExtensions.run(arguments) != nil
      }.value
      if didApply {
        actionError = nil
      } else {
        actionError =
          "macOS's pluginkit could not apply that change. Open Extension Settings to change it "
          + "by hand."
      }
      await refreshDiagnosis()
    }
  }

  // MARK: - Preferences

  private var preferencesSection: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Preferences")
        .font(.headline)
      Toggle(
        "Show the Arcasiles signature",
        isOn: Binding(
          get: { showsSignature },
          set: { newValue in
            showsSignature = newValue
            preferences.showsSignature = newValue
            PreviewWindowManager.shared.refreshSignatures()
          })
      )
      .toggleStyle(.switch)
      Text(
        "The signature is the Arcasiles logo and amber line, kept at the bottom of every "
          + "preview in its own band below the text whenever the panel has room for the band "
          + "plus 120 points of text (a shorter panel hides it). Turn it off for screen "
          + "sharing or recordings; the text takes the band back and the choice is saved at once."
      )
      .font(.callout)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
    }
  }

}

// The window grew past SwiftLint's type body length limit, so the sample section lives in an
// extension of the same view.
extension HostView {
  // MARK: - Try it and the keyboard

  private var finderSection: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("See it working")
        .font(.headline)
      Text("Select a Markdown, code or configuration file in Finder and press the space bar.")
        .font(.callout)
        .foregroundStyle(.secondary)
      HStack {
        Button("Preview the Sample Markdown") { openSample("Welcome", "md") }
        Button("Open the .ts Sample") { openSample("Sample", "ts") }
      }

      Divider()

      Text("TypeScript and large files")
        .font(.headline)
      Text(
        "macOS hands `.ts` and `.mts` to the system as video, so Quick Look never shows them. "
          + "Open them — and files over \(budget.maximumBytes.formatted(.byteCount(style: .file))) — "
          + "in a Spacebar window: drag the file onto the Dock icon, choose Open With › Spacebar, "
          + "press ⌘O here, or use the service below."
      )
      .font(.callout)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)

      Text(
        "For a keyboard shortcut in Finder, open System Settings › Keyboard › Keyboard Shortcuts "
          + "› Services, find “Preview with Arcasiles…” under Files, tick it and assign a shortcut."
      )
      .font(.callout)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
      Button("Open Keyboard Settings") {
        NSWorkspace.shared.open(Self.keyboardSettingsURL)
      }
    }
  }

  private var footer: some View {
    Text(
      "Reads up to \(budget.maximumBytes.formatted(.byteCount(style: .file))) of a file and "
        + "colours up to \(budget.highlightedBytes.formatted(.byteCount(style: .file)))."
    )
    .font(.caption)
    .foregroundStyle(.tertiary)
  }

  private func openSample(_ name: String, _ ext: String) {
    guard let url = Bundle.main.url(forResource: name, withExtension: ext) else { return }
    PreviewWindowManager.shared.open(url)
  }
}

#Preview {
  HostView()
}
