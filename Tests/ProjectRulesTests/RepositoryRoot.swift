import Foundation
import Testing

/// Where the repository's own files are, found from this file's path so these tests read the
/// sources they describe and not a copy of them.
enum RepositoryRoot {
  static let url = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

  /// The whole repository file at a repository-relative path.
  static func contents(of relativePath: String) throws -> String {
    try String(contentsOf: url.appending(path: relativePath), encoding: .utf8)
  }

  /// Whether a repository-relative path exists.
  static func exists(_ relativePath: String) -> Bool {
    FileManager.default.fileExists(atPath: url.appending(path: relativePath).path)
  }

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

  /// A decoded property list at a repository-relative path.
  static func propertyList(at relativePath: String) throws -> [String: Any] {
    let data = try Data(contentsOf: url.appending(path: relativePath))
    let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
    return try #require(plist as? [String: Any])
  }
}
