# Every agent answers one self-contained request: its instructions, then data.
class ApplicationAgent < RubyLLM::Agent
  # A runaway guard, above the longest page an agent writes plus its reasoning.
  MAX_OUTPUT_TOKENS = 16_000

  # Explicit-only prompt caching: OpenAI caches only up to a marked breakpoint (the end of the
  # instructions, see .cached_instructions), so the request's data, never reused, isn't billed
  # at the higher cache-write rate the default implicit breakpoint would charge for it.
  caching mode: "explicit"
  max_output_tokens MAX_OUTPUT_TOKENS

  # The agent's prompt template as the request's cacheable prefix. The provider reads cached
  # input at a tenth of the price or less once the prefix passes its minimum (1,024 tokens).
  def self.cached_instructions
    instructions(cache_until_here: true) { prompt("instructions") }
  end
end
