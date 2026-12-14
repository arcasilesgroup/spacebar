// A small Dart file, enough of the language to colour.
import 'dart:collection';

const limit = 3;

/// Counts how often each word appears.
Map<String, int> counts(String text) {
  final counts = SplayTreeMap<String, int>();
  for (final word in text.split(' ')) {
    final key = word.toLowerCase();
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return counts;
}

void main() {
  final result = counts('the quick brown fox');
  print('${result.length} distinct words');
}
