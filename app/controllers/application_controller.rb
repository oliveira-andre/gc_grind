class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  # An app drawing the preview of a link is let through whatever browser it says it is: Messages on an iPhone fetches
  # the page as Safari 9, and would be given "unsupported browser" in place of the page that names the app's icon.
  allow_browser versions: :modern, unless: :link_preview?

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Everything belongs to a profile, so nothing is shown or changed before the browser has said which one it is.
  before_action :require_profile
  helper_method :current_profile

  private
    def current_profile
      return @current_profile if defined?(@current_profile)

      @current_profile = Profile.find_by(id: cookies.signed[:profile_id])
    end

    def require_profile
      redirect_to new_session_path, status: :see_other unless current_profile
    end

    # The two names such an app adds to whatever else it calls itself, so that sites answer it as they answer Facebook
    # and Twitter, the first to draw previews.
    def link_preview?
      request.user_agent.to_s.match?(/facebookexternalhit|Twitterbot/i)
    end

    # Kept by the browser until the profile is switched there: with no password to type, logging in again and again
    # would protect nothing.
    def open_profile(profile)
      cookies.signed.permanent[:profile_id] = { value: profile.id, httponly: true, same_site: :lax }
    end

    # The state a tick asks for: true or false, or nil (flip what is stored) when the request does not say.
    def wanted_state
      ActiveModel::Type::Boolean.new.cast(params[:on])
    end
end
