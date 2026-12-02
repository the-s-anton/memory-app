# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the
# log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw,
  :email,
  :secret,
  :token,
  :_key,
  :crypt,
  :salt,
  :certificate,
  :otp,
  :ssn,
  :cvv,
  :cvc,
  :code,
  # Memory Markdown (web form body, MCP markdown argument) can hold what the write checks reject.
  :body,
  :markdown,
  # What an assistant asks memory to forget.
  :fact,
  # Search words (web `q`, MCP `query`) can be private questions about what memory holds.
  /\Aq\z/,
  :query
]
