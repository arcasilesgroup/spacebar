/* A small C module, enough of the language to colour. */
#include <stddef.h>
#include <stdio.h>
#include <string.h>

#define MAX_WORDS 64

static size_t count_words(const char *text) {
  size_t words = 0;
  const char *cursor = text;
  while (*cursor != '\0') {
    while (*cursor == ' ') cursor++;
    if (*cursor == '\0') break;
    words++;
    while (*cursor != ' ' && *cursor != '\0') cursor++;
  }
  return words;
}

int main(void) {
  printf("%zu words\n", count_words("the quick brown fox"));
  return 0;
}
