class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private
    # The state a tick asks for: true or false, or nil (flip what is stored) when the request does not say.
    def wanted_state
      ActiveModel::Type::Boolean.new.cast(params[:on])
    end
end
