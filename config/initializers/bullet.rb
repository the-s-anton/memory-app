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
  end
end
