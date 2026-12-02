# Edit distance (levenshtein) for names typed with swapped or wrong letters; trigrams miss
# transpositions in short words ("Aaorn" shares two of five trigrams with "Aaron").
class EnableFuzzystrmatch < ActiveRecord::Migration[8.1]
  def change
    enable_extension "fuzzystrmatch"
  end
end
