// A small F# file, enough of the language to colour.
module Words

open System

[<Literal>]
let Limit = 3

/// Counts how often each word appears.
let countWords (text: string) =
    text.Split(' ')
    |> Array.countBy (fun word -> word.ToLowerInvariant())
    |> Map.ofArray

[<EntryPoint>]
let main _ =
    let counts = countWords "the quick brown fox"
    printfn "%d distinct words" counts.Count
    0
