class CharactersController < ApplicationController
  def index
    @characters = all_characters
    @summary = AccountSummary.new(@characters)
  end

  def toggle_dungeon
    return head :not_found unless Catalog.dungeon(params[:key])

    @character = Character.find(params[:id])
    @character.toggle_dungeon!(params[:key])

    respond_to do |format|
      format.turbo_stream { @summary = AccountSummary.new(all_characters) }
      format.html { redirect_to root_path }
    end
  end

  private
    def all_characters
      Character.ordered.includes(:pieces)
    end
end
