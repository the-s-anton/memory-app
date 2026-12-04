module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
  def authenticated?
    resume_session
  end

  def require_authentication
    resume_session || request_authentication
  end

  def resume_session
    Current.session ||= find_session_by_cookie
  end

  # An expired session is removed, and the browser asked to sign in again.
  def find_session_by_cookie
    session = Session.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
    if session&.expired?
      session.destroy
      cookies.delete(:session_id)
      nil
    else
      session&.tap(&:record_activity)
    end
  end

  def request_authentication
    session[:return_to_after_authenticating] = request.url if request.get? || request.head?
    redirect_to new_session_path
  end

  def after_authentication_url
    session.delete(:return_to_after_authenticating) || root_url
  end

  # remember: stay signed in on this device (a lasting cookie), or until the browser closes.
  def start_new_session_for(user, email_address:, remember: true)
    user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip,
      email_address:, remember:
    ).tap do |session|
      Current.session = session
      cookie = { value: session.id, httponly: true, same_site: :lax }
      cookie[:expires] = Session::ABSOLUTE_TIMEOUT.from_now if remember
      cookies.signed[:session_id] = cookie
    end
  end

  def terminate_session
    Current.session.destroy
    cookies.delete(:session_id)
  end
end
