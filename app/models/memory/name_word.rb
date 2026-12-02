# One word of an account's page titles and aliases, lowercased without accents. A query word
# that no page holds is compared against this vocabulary to find the name it misspells; a few
# thousand distinct words per account keep that comparison fast at any number of pages.
class Memory::NameWord < ApplicationRecord
  SPLIT_SQL = "regexp_split_to_table(lower(unaccent(:names)), '\\W+') AS word"
  WORD_LENGTH_MINIMUM = 2
  REMEMBER_SQL = <<~SQL.squish
    INSERT INTO memory_name_words (account_id, word)
    SELECT DISTINCT CAST(:account_id AS uuid), word FROM #{SPLIT_SQL} WHERE length(word) >= :minimum
    ON CONFLICT (account_id, word) DO NOTHING
  SQL
  # Vocabulary words within the edit limit of each query word: one edit for short words, which
  # would otherwise match too many names.
  CORRECTIONS_SQL = <<~SQL.squish
    SELECT DISTINCT query_word, word
    FROM memory_name_words, unnest(ARRAY[:words]::text[]) AS query_word
    WHERE account_id IN (:account_ids) AND word <> query_word
      AND levenshtein_less_equal(query_word, word, :distance) <=
        CASE WHEN length(query_word) >= :typo_length THEN :distance ELSE 1 END
  SQL
  # Words of the given names that no remaining title or alias of the account still holds.
  UNUSED_SQL = <<~SQL.squish
    DELETE FROM memory_name_words
    WHERE account_id = :account_id AND word IN (SELECT word FROM #{SPLIT_SQL})
      AND NOT EXISTS (
        SELECT 1 FROM memories
        WHERE memories.account_id = :account_id
          AND lower(unaccent(memories.title || ' ' || array_to_string(memories.aliases, ' ')))
            ~ ('\\m' || memory_name_words.word || '\\M'))
  SQL

  belongs_to :account

  class << self
    def remember(account, names)
      execute(REMEMBER_SQL, account_id: account.id, names: names.join(" "),
        minimum: WORD_LENGTH_MINIMUM
      )
    end

    # Forgotten names leave the vocabulary unless another page still uses them.
    def forget_unused(account, names)
      execute(UNUSED_SQL, account_id: account.id, names: names.join(" "))
    end

    # { query word => [vocabulary words a few edits away] } in the given accounts.
    def corrections(account_ids, words)
      rows = connection.select_rows(sanitize_sql_array([
        CORRECTIONS_SQL,
        {
          account_ids:,
          words:,
          distance: Memory::NAME_EDIT_DISTANCE,
          typo_length: Memory::NAME_TYPO_LENGTH
        }
      ]
                                                      )
                                   )
      rows.group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
    end

    private
    def execute(fragment, **binds)
      connection.execute(sanitize_sql_array([ fragment, binds ]))
    end
  end
end
