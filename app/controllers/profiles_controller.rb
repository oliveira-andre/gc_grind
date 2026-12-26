class ProfilesController < ApplicationController
  skip_before_action :require_profile

  # A new profile gets every character of the game and is logged in. One that cannot be made goes back to the login
  # screen, which says why.
  def create
    @profile = Profile.start(params.expect(profile: [ :username ])[:username])

    if @profile.persisted?
      open_profile @profile
      redirect_to root_path, status: :see_other
    else
      render "sessions/new", status: :unprocessable_content
    end
  end
end
