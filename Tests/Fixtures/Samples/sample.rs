//! A small Rust module, enough of the language to colour.
use std::collections::HashMap;

/// Counts how often each word appears.
pub fn count_words(text: &str) -> HashMap<String, usize> {
    let mut counts = HashMap::new();
    for word in text.split_whitespace() {
        *counts.entry(word.to_lowercase()).or_insert(0) += 1;
    }
    counts
}

fn main() {
    let counts = count_words("the quick brown fox");
    println!("{} distinct words", counts.len());
}
