// A small TypeScript module, enough of the language to colour.
import { readFile } from "node:fs/promises";

const LIMIT = 3;

export interface WordCount {
  readonly spelling: string;
  readonly occurrences: number;
}

/**
 * Counts how often each word appears.
 */
export function countWords(text: string): WordCount[] {
  const counts = new Map<string, number>();
  for (const word of text.split(/\s+/)) {
    const key = word.toLowerCase();
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return [...counts]
    .map(([spelling, occurrences]) => ({ spelling, occurrences }))
    .sort((a, b) => b.occurrences - a.occurrences)
    .slice(0, LIMIT);
}
