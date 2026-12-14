# A small Ruby module, enough of the language to colour.
require "set"

module Words
  LIMIT = 3

  # Counts how often each word appears.
  def self.count(text)
    text.split.each_with_object(Hash.new(0)) do |word, counts|
      counts[word.downcase] += 1
    end
  end

  def self.report(text)
    count(text).sort_by { |word, total| -total }.first(LIMIT).to_h
  end
end

puts Words.report("the quick brown fox").inspect
