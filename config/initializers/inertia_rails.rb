InertiaRails.configure do |config|
  config.version = -> { ViteRuby.digest }
  config.layout = "inertia"
  config.always_include_errors_hash = true
  # @inertiajs/react 3 reads the first page from a JSON <script> element and keeps #fragments
  # across redirects.
  config.use_script_element_for_initial_page = true
  config.convert_fragment_redirects = true
  # Page props in the browser's history are encrypted with a per-tab key that signing out
  # clears (SignOutForm), so Back on a shared browser doesn't show memory pages.
  config.encrypt_history = true
end
