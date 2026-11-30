if defined?(Bullet)
  Rails.application.config.after_initialize do
    Bullet.enable = true
    Bullet.alert = false
    Bullet.console = false
    Bullet.add_footer = false
    Bullet.skip_html_injection = true
    Bullet.n_plus_one_query_enable = true
    Bullet.unused_eager_loading_enable = true
    Bullet.counter_cache_enable = true
    Bullet.rails_logger = true
    Bullet.bullet_logger = true
    Bullet.raise = Rails.env.test?

    # RubyLLM preloads these on every message when it loads a conversation (ask_later, complete),
    # whether or not that conversation has tool calls, usage rows or attachments.
    %i[ ruby_llm_tool_calls ruby_llm_usages attachments_attachments ].each do |association|
      Bullet.add_safelist type: :unused_eager_loading, class_name: "Message",
        association: association
    end
  end
end
