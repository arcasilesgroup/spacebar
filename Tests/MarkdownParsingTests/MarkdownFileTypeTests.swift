import Foundation
import MarkdownParsing
import Testing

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

  @Test("The type the extension claims is the one the system calls Markdown")
  func theClaimedTypeIsMarkdown() {
    #expect(MarkdownFileType.contentType == "net.daringfireball.markdown")
  }
}
