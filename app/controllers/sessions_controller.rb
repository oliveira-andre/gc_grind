# Logging in is saying which profile is yours: a username and no password.
class SessionsController < ApplicationController
  skip_before_action :require_profile

  def new
    @profile = Profile.new
  end

  def create
    if (profile = Profile.named(params[:username]))
      open_profile profile
      redirect_to root_path, status: :see_other
    else
      @typed = Profile.new(username: params[:username].to_s).username
      @profile = Profile.new
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    cookies.delete(:profile_id)
    redirect_to new_session_path, status: :see_other
  end
end
