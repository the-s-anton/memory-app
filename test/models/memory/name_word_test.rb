require "test_helper"

class Memory::NameWordTest < ActiveSupport::TestCase
  setup do
    @membership = memberships(:ada_personal)
    @account = @membership.account
  end

  test "titles and aliases add their words, and a forgotten page takes along only its own" do
    @account.memories.create!(creator: @membership,
      body: "---\ntitle: Aaron Castillo\nkind: person\naliases: [Ron]\n---\nIn Lisbon.\n"
    )
    carla = @account.memories.create!(creator: @membership,
      body: "---\ntitle: Carla Castillo\nkind: person\n---\nIn Madrid.\n"
    )

    assert_equal %w[ aaron carla castillo ron ], words & %w[ aaron carla castillo ron ]

    carla.forget(by: @membership, origin: :mcp)

    assert_equal %w[ aaron castillo ron ], words & %w[ aaron carla castillo ron ]
  end

  test "a misspelled word finds the names a few edits away, only one edit for short words" do
    @account.memories.create!(creator: @membership,
      body: "---\ntitle: Marta Park\nkind: person\n---\nIn Seoul.\n"
    )

    assert_equal({ "matra" => [ "marta" ], "parx" => [ "park" ] },
      Memory::NameWord.corrections([ @account.id ], %w[ matra parx pakr ]).transform_values(&:sort)
    )
  end

  private
  def words
    @account.reload.then { Memory::NameWord.where(account: it).order(:word).pluck(:word) }
  end
end
