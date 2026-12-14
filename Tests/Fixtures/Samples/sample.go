// Package main counts words, in Go this time.
package main

import (
	"fmt"
	"strings"
)

const separator = " "

func countWords(text string) map[string]int {
	counts := make(map[string]int)
	for _, word := range strings.Split(text, separator) {
		counts[strings.ToLower(word)]++
	}
	return counts
}

func main() {
	fmt.Println(len(countWords("the quick brown fox")))
}
