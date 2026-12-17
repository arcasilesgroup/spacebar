// Copy written for both the pages and the plain-text files marks code with backticks, the way
// Markdown does. llms.txt keeps the backticks, the structured data drops them, and a page turns
// each span into <code>. The copy is written in this repository, so it is escaped as text first.

const htmlEscapes: Record<string, string> = {
  "&": "&amp;",
  "<": "&lt;",
  ">": "&gt;",
  '"': "&quot;",
};

function escapeHtml(text: string): string {
  return text.replace(/[&<>"]/g, (character) => htmlEscapes[character]);
}

/** The text as HTML, with every `code` span wrapped in a <code> element. */
export function inlineCodeToHtml(text: string): string {
  return escapeHtml(text).replace(/`([^`]+)`/g, "<code>$1</code>");
}

/** The text without its backticks, for readers that do not render Markdown. */
export function inlineCodeToPlainText(text: string): string {
  return text.replace(/`([^`]+)`/g, "$1");
}
