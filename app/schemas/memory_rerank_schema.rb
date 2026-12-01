class MemoryRerankSchema < Schematist::Schema
  array :scores, description: "One score for every passage" do
    object do
      integer :index, description: "The passage's index attribute"
      number :score, minimum: 0, maximum: 10,
        description: "How well the passage answers the query, from 0 (unrelated) to 10 (answers it)"
    end
  end
end
