// A small C# file, enough of the language to colour.
using System;
using System.Collections.Generic;
using System.Linq;

namespace Words;

public sealed class WordCounter
{
    private const int Limit = 3;

    public IReadOnlyDictionary<string, int> Counts(string text) =>
        text.Split(' ')
            .GroupBy(word => word.ToLowerInvariant())
            .ToDictionary(group => group.Key, group => group.Count());

    public static void Main() => Console.WriteLine(new WordCounter().Counts("a b").Count);
}
