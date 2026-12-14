# A small Elixir module, enough of the language to colour.
defmodule Words do
  @moduledoc "Counts how often each word appears."

  @limit 3

  @spec counts(String.t()) :: map()
  def counts(text) do
    text
    |> String.split(" ")
    |> Enum.frequencies_by(&String.downcase/1)
  end

  def report(text) do
    text |> counts() |> Enum.take(@limit)
  end
end

IO.inspect(Words.report("the quick brown fox"))
