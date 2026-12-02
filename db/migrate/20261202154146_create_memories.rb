# A memory page. Keyword search reads the stored, GIN-indexed search_document (Memory::Searchable
# keeps it current) instead of building a tsvector per page on every query; semantic search reads
# half-precision embeddings, which halve the HNSW indexes at no measurable loss of recall.
class CreateMemories < ActiveRecord::Migration[8.1]
  # Account-scoped semantic search relies on pgvector 0.8's iterative index scans
  # (Memory.with_iterative_index_scan) to return enough neighbours.
  MINIMUM_PGVECTOR = Gem::Version.new("0.8.0")

  def change
    enable_extension "vector"
    enable_extension "pg_trgm"
    enable_extension "unaccent"
    # Edit distance for misspelled names; trigrams miss transpositions in short words.
    enable_extension "fuzzystrmatch"
    reversible { |direction| direction.up { require_iterative_index_scans } }

    create_table :memories, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true, index: false
      t.references :creator, null: false, type: :uuid, foreign_key: { to_table: :memberships }
      t.string :slug, null: false
      t.string :title, null: false, index: { using: :gin, opclass: :gin_trgm_ops }
      t.string :kind, null: false
      t.string :summary, null: false, default: ""
      t.text :body, null: false
      t.string :aliases, null: false, default: [], array: true
      t.string :status, null: false, default: "active"
      t.references :merged_into, type: :uuid,
        foreign_key: { to_table: :memories, on_delete: :nullify }
      t.string :content_digest, null: false
      t.tsvector :search_document, null: false, index: { using: :gin }
      t.halfvec :embedding, limit: 1536, index: { using: :hnsw, opclass: :halfvec_cosine_ops }
      t.string :embedding_model

      # Counted as the page is saved and read, so analytics never parse pages or count reads.
      t.integer :facts_count, null: false, default: 0
      t.integer :linked_facts_count, null: false, default: 0
      t.integer :superseded_facts_count, null: false, default: 0
      t.integer :reads_count, null: false, default: 0
      t.datetime :last_read_at

      t.timestamps

      t.index %i[ account_id slug ], unique: true
      t.index %i[ account_id updated_at ]
      t.index %i[ account_id reads_count ]
    end
  end

  private
  def require_iterative_index_scans
    version = select_value("SELECT extversion FROM pg_extension WHERE extname = 'vector'")
    if Gem::Version.new(version) < MINIMUM_PGVECTOR
      raise "pgvector #{version} has no iterative index scans; install #{MINIMUM_PGVECTOR} or later"
    end
  end
end
