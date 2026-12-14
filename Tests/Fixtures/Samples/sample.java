// A small Java file, enough of the language to colour.
package dev.arcasiles.words;

import java.util.HashMap;
import java.util.Map;

public final class WordCounter {
  private static final int LIMIT = 3;

  /** Counts how often each word appears. */
  public Map<String, Integer> counts(String text) {
    Map<String, Integer> counts = new HashMap<>();
    for (String word : text.split(" ")) {
      counts.merge(word.toLowerCase(), 1, Integer::sum);
    }
    return counts;
  }

  public static void main(String[] args) {
    System.out.println(new WordCounter().counts("the quick brown fox").size());
  }
}
