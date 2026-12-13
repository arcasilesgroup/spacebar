import Foundation
import MarkdownParsing
import Testing
import UniformTypeIdentifiers

@Suite("Which files are Markdown")
struct MarkdownFileTypeTests {
  @Test(
    "The extensions Markdown writers use are Markdown",
    arguments: ["README.md", "notes.markdown", "A.MD", "doc.mdown", "doc.mkd", "doc.mdwn", "x.mdx"]
  )
  func markdownExtensions(fileName: String) {
    #expect(MarkdownFileType.isMarkdown(URL(filePath: "/tmp/\(fileName)")))
  }

  @Test(
    "Other text is not Markdown",
    arguments: ["main.swift", "Cargo.toml", "notes.txt", "Makefile", "archive.md.zip", "data.json"]
  )
  func otherFilesAreNotMarkdown(fileName: String) {
    #expect(!MarkdownFileType.isMarkdown(URL(filePath: "/tmp/\(fileName)")))
  }

  @Test("The extensions macOS knows resolve to the type it calls Markdown, which is claimed")
  func systemExtensionsResolveToAClaimedType() throws {
    for pathExtension in ["md", "markdown"] {
      let type = try #require(UTType(filenameExtension: pathExtension))
      #expect(type.conforms(to: try #require(UTType(MarkdownFileType.systemType))))
    }
    #expect(MarkdownFileType.contentTypes.first == MarkdownFileType.systemType)
  }

  @Test(
    "The dynamic type every other Markdown extension derives is one the extension claims",
    arguments: MarkdownFileType.importedExtensions.sorted())
  func importedExtensionsDynamicTypesAreClaimed(pathExtension: String) throws {
    let type = try #require(UTType(filenameExtension: pathExtension))
    #expect(
      !type.isDynamic || MarkdownFileType.contentTypes.contains(type.identifier),
      ".\(pathExtension) derives \(type.identifier), which the extension does not claim")
  }
}
