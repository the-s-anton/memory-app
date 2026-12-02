# Memory pages, skills and history render Markdown written by assistants. It is sanitized on the
# server; this policy is the second line: no script but our own bundles, no plugins, no framing.
# Styles allow inline because the design system's dialogs and toasts inject style elements.
# No form-action: Chrome applies it to the redirect after the OAuth consent form, which leaves
# for the assistant's own callback URL.
# https://guides.rubyonrails.org/security.html#content-security-policy-header
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.script_src :self
    policy.style_src :self, :unsafe_inline
    policy.img_src :self, :data
    policy.font_src :self, :data
    policy.connect_src :self
    policy.object_src :none
    policy.base_uri :self
    policy.frame_ancestors :none

    # Vite's dev server serves modules and hot updates from its own port (config/vite.json).
    if Rails.env.development?
      vite = "localhost:#{ViteRuby.config.port}"
      policy.script_src(*policy.script_src, "http://#{vite}")
      policy.style_src(*policy.style_src, "http://#{vite}")
      policy.connect_src(*policy.connect_src, "http://#{vite}", "ws://#{vite}")
      policy.font_src(*policy.font_src, "http://#{vite}")
      policy.img_src(*policy.img_src, "http://#{vite}")
    end
  end

  # The React refresh preamble vite_rails writes in development is inline; it carries this nonce.
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[ script-src ]
end
