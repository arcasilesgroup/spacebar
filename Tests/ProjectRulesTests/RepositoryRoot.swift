import Foundation

/// Where the repository's own files are, found from this file's path so these tests read the
/// sources they describe and not a copy of them.
enum RepositoryRoot {
  static let url = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

  /// Every Swift file under one repository-relative folder.
  static func swiftFileContents(under folderPath: String) throws -> [String] {
    let folder = url.appending(path: folderPath)
    guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
    else {
      return []
    }
    var contents: [String] = []
    for case let file as URL in walker where file.pathExtension == "swift" {
      contents.append(try String(contentsOf: file, encoding: .utf8))
    }
    return contents
  }
}
