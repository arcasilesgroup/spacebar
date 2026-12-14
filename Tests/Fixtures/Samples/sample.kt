// A small Kotlin file, enough of the language to colour.
package dev.arcasiles.words

private const val LIMIT = 3

/** Counts how often each word appears. */
fun counts(text: String): Map<String, Int> =
    text.split(" ").groupingBy { it.lowercase() }.eachCount()

fun main() {
    val counts = counts("the quick brown fox")
    when {
        counts.isEmpty() -> println("no words")
        else -> println("${counts.size} distinct words")
    }
}
