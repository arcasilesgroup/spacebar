-- A small Lua module, enough of the language to colour.
local Words = {}

local limit = 3

--- Counts how often each word appears.
function Words.counts(text)
  local counts = {}
  for word in text:gmatch("%S+") do
    local key = word:lower()
    counts[key] = (counts[key] or 0) + 1
  end
  return counts
end

return Words
