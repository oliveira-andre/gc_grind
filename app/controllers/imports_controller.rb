# Importing the player's spreadsheet into the profile that is logged in, in three steps: choose the file, look at what
# it would change, then make the changes. Nothing is saved before the last one.
class ImportsController < ApplicationController
  # The player's sheet is 50 KB.
  FILE_LIMIT = 2.megabytes
  # How long a look at a file can still be applied.
  GOOD_FOR = 1.hour

  def new
  end

  # Reads the file and shows what it would change.
  def create
    file = params[:file]
    return refuse("Choose the spreadsheet's .xlsx file first.") unless file.respond_to?(:tempfile)
    return refuse("That file is bigger than a sheet of the game could be.") if file.size > FILE_LIMIT

    reading = SheetImport.read(file.tempfile.path)
    @problems = reading.problems
    @plan = plan(reading.characters, reading.prop_columns)
    # The page carries the reading to the next step, signed, so what is applied is what was shown and nothing else.
    @reading = verifier.generate({ "profile" => current_profile.id, "characters" => reading.characters,
                                   "prop_columns" => reading.prop_columns }, expires_in: GOOD_FOR)
    render :preview
  rescue Xlsx::Unreadable, SheetImport::NotTheSheet => error
    refuse(error.message)
  end

  # Makes the changes of a reading this profile was shown: all of them or none.
  def apply
    reading = verifier.verified(params[:reading].to_s)
    unless reading.is_a?(Hash) && reading["profile"] == current_profile.id
      return redirect_to new_import_path, alert: "That look at the file is no longer good. Read the file again.", status: :see_other
    end

    changed = plan(reading["characters"], reading["prop_columns"]).apply!
    redirect_to root_path, notice: "Imported: #{helpers.pluralize(changed, "character")} changed.", status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    record = error.record
    owner = record.is_a?(Piece) ? record.character : record
    redirect_to new_import_path, status: :see_other,
                                 alert: "Nothing was imported: #{owner.name}: #{record.errors.full_messages.to_sentence}."
  end

  private
    def plan(characters, prop_columns)
      SheetImport::Plan.new(current_profile, characters:, prop_columns:)
    end

    def verifier
      Rails.application.message_verifier("sheet-import")
    end

    def refuse(reason)
      @refusal = reason
      render :new, status: :unprocessable_content
    end
end
