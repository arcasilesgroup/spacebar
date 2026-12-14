// A small TSX component, enough of the language to colour.
import { useMemo, useState } from "react";

interface WordListProps {
  readonly text: string;
  readonly limit?: number;
}

export function WordList({ text, limit = 3 }: WordListProps) {
  const [filter, setFilter] = useState("");

  const words = useMemo(() => {
    const counts = new Map<string, number>();
    for (const word of text.split(/\s+/)) {
      counts.set(word, (counts.get(word) ?? 0) + 1);
    }
    return [...counts].filter(([word]) => word.includes(filter));
  }, [text, filter]);

  return (
    <ul className="words">
      {words.slice(0, limit).map(([word, count]) => (
        <li key={word}>
          {word}: {count}
        </li>
      ))}
      <input value={filter} onChange={(event) => setFilter(event.target.value)} />
    </ul>
  );
}
