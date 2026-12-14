// A small JavaScript module, enough of the language to colour.
import { readFile } from "node:fs/promises";

const LIMIT = 3;

/**
 * Counts how often each word appears.
 * @param {string} text
 * @returns {Map<string, number>}
 */
export function countWords(text) {
  const counts = new Map();
  for (const word of text.split(/\s+/)) {
    const key = word.toLowerCase();
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return counts;
}

export async function report(path) {
  const text = await readFile(path, "utf8");
  return [...countWords(text)].sort((a, b) => b[1] - a[1]).slice(0, LIMIT);
}
