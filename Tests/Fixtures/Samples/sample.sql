-- A small SQL file, enough of the language to colour.
CREATE TABLE words (
    id INTEGER PRIMARY KEY,
    spelling TEXT NOT NULL,
    occurrences INTEGER NOT NULL DEFAULT 0,
    counted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

/* The three most frequent words. */
SELECT spelling, SUM(occurrences) AS total
FROM words
WHERE length(spelling) > 2
GROUP BY spelling
ORDER BY total DESC
LIMIT 3;

UPDATE words SET occurrences = occurrences + 1 WHERE spelling = 'fox';
DELETE FROM words WHERE occurrences = 0;
