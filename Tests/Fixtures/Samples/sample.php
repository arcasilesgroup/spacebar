<?php
// A small PHP file, enough of the language to colour.
declare(strict_types=1);

namespace Arcasiles\Words;

const LIMIT = 3;

/** Counts how often each word appears. */
function counts(string $text): array
{
    $counts = [];
    foreach (explode(' ', $text) as $word) {
        $key = strtolower($word);
        $counts[$key] = ($counts[$key] ?? 0) + 1;
    }
    arsort($counts);
    return array_slice($counts, 0, LIMIT, true);
}

print_r(counts('the quick brown fox'));
