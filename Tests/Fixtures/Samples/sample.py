"""A small Python module, enough of the language to colour."""
from collections import Counter
from pathlib import Path

LIMIT = 3


def count_words(text: str) -> Counter[str]:
    """Counts how often each word appears."""
    return Counter(word.lower() for word in text.split())


def main() -> None:
    words = count_words("the quick brown fox")
    for word, count in words.most_common(LIMIT):
        print(f"{word}: {count}")


if __name__ == "__main__":
    main()
