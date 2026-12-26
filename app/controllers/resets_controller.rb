class ResetsController < ApplicationController
  def create
    scope = params[:scope]
    return head :unprocessable_content unless DungeonReset::SCOPES.include?(scope)

    count = DungeonReset.run!(scope, current_profile.characters)
    redirect_to root_path, notice: helpers.reset_notice(scope, count), status: :see_other
  end
end
