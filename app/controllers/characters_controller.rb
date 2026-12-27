class CharactersController < ApplicationController
  def index
    @characters = all_characters
    @summary = AccountSummary.new(@characters)
  end

  def show
    @character = characters.find(params[:id])
  end

  def update
    @character = characters.find(params[:id])

    if @character.update(character_params)
      render_details
    else
      errors = @character.errors.full_messages
      @character.restore_attributes # The page shows what is stored, not the refused input.
      render_details errors:, status: :unprocessable_content
    end
  end

  # The place is where the card was dropped, counted from 1 among all the cards. The page already shows the new order,
  # so there is nothing to send back.
  def move
    @character = characters.find(params[:id])
    place = Integer(params[:position], exception: false)
    position = characters.ordered.offset(place - 1).pick(:position) if place&.positive?
    return head :unprocessable_content unless position

    @character.insert_at(position)

    respond_to do |format|
      format.turbo_stream { head :no_content }
      format.html { redirect_to root_path, status: :see_other }
    end
  end

  # Every card back where a new board has it. The button asks before it gets here.
  def restore_order
    current_profile.restore_initial_order!
    redirect_to root_path, notice: "The board is back in its initial order.", status: :see_other
  end

  def toggle_dungeon
    return head :not_found unless Catalog.dungeon(params[:key])

    @character = characters.find(params[:id])
    @character.toggle_dungeon!(params[:key], on: wanted_state)

    respond_to do |format|
      format.turbo_stream { @summary = AccountSummary.new(all_characters) }
      format.html { redirect_to root_path }
    end
  end

  # One dungeon for several characters at once: done or not done, as on says, for the ones named in ids. All of them or
  # none: a character that is not this profile's stops it before anybody is marked.
  def mark_dungeon
    return head :not_found unless Catalog.dungeon(params[:key])

    on = wanted_state
    ids = Array(params[:ids]).compact_blank.map(&:to_s).uniq
    return head :unprocessable_content if on.nil? || ids.empty?

    @characters = all_characters.where(id: ids).to_a
    return head :not_found unless @characters.size == ids.size

    Character.transaction do
      @characters.each { |character| character.toggle_dungeon!(params[:key], on:) }
    end

    respond_to do |format|
      format.turbo_stream { @summary = AccountSummary.new(all_characters) }
      format.html { redirect_to root_path }
    end
  end

  def toggle_title
    return head :not_found unless Catalog.title_keys.include?(params[:key])

    @character = characters.find(params[:id])
    @character.toggle_title!(params[:key], on: wanted_state)
    render_details
  end

  private
    def character_params
      params.expect(character: %i[ power_k frag_infinito tier infinito_3 infinite_cycle cristais_missoes ])
    end

    def render_details(errors: [], status: :ok)
      respond_to do |format|
        format.turbo_stream { render :details, locals: { errors: }, status: }
        format.html { redirect_to character_path(@character), status: :see_other }
      end
    end

    # The profile's own: a character of another profile is not found.
    def characters
      current_profile.characters
    end

    def all_characters
      characters.ordered.includes(:pieces)
    end
end
