class PiecesController < ApplicationController
  before_action :set_piece

  def toggle_owned
    @piece.toggle_owned!(on: wanted_state)
    render_gear
  end

  def toggle_prop
    return head :not_found unless Catalog.prop_keys_for(@piece.kind).include?(params[:key])

    @piece.toggle_prop!(params[:key], on: wanted_state)
    render_gear
  rescue ActiveRecord::RecordInvalid => error # One prop more than the piece holds.
    render_gear refused: error.record.errors.full_messages.to_sentence
  end

  private
    def set_piece
      @piece = current_profile.pieces.find(params[:id]) # Another profile's piece is not found.
    end

    # Loads the character after the tick, so the reply also shows ticks saved by other requests, and after a refusal
    # what is stored.
    def render_gear(refused: nil)
      @character = current_profile.characters.find(@piece.character_id)

      respond_to do |format|
        format.turbo_stream do
          render "pieces/gear", locals: { refused: }, status: refused ? :unprocessable_content : :ok
        end
        format.html do
          redirect_to character_path(@character), status: :see_other, notice: ("Not saved: #{refused}." if refused)
        end
      end
    end
end
