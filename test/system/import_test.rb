require "application_system_test_case"
require "support/player_sheet"

class ImportSystemTest < ApplicationSystemTestCase
  include PlayerSheet

  setup do
    @uno = create_character(name: "UNO", position: 1, power_k: 1200, tier: "caos")
    @arme = create_character(name: "ARME", position: 2, power_k: 550)
    @sheet = player_sheet({ name: "UNO", power: ">2000K", grade: "CAOS", renak: "OK", props: { "Elmo" => "TTTTT" } },
                          { name: "ARME", power: ">1350K", grade: "DIMENSIONAL" })
    visit root_path
  end

  test "from the board: choose the file, look at what would change, apply, and the board has it" do
    click_link "Import a spreadsheet"
    assert_selector "h1", text: "Import a spreadsheet"
    read_the_file @sheet

    assert_selector "h1", text: "What the import would change"
    assert_text "2 of your 2 characters would change"
    within("##{dom_id(@uno, :import)}") do
      assert_text "Power: 1200K → 2000K"
      assert_text "Props: 0 → 5 of 72"
      find("summary").click
      assert_text "Elmo: + Acerto Crítico, Dano Crítico, Ataque, Ataque Especial, Back Attack"
    end
    assert_equal [ 1200, 550 ], [ @uno.reload.power_k, @arme.reload.power_k ]

    accept_confirm("Change 2 characters as shown? There is no undo.") { click_button "Apply these changes" }
    assert_text "Imported: 2 characters changed."
    assert_selector "##{dom_id(@uno, :card)}", text: "2000K"
    assert_selector "##{dom_id(@uno, :card)}", text: "5/72"
    assert_selector "##{dom_id(@arme, :card)}", text: "1350K"
    assert_equal [ 2000, 1350, "dimensional" ], [ @uno.reload.power_k, @arme.reload.power_k, @arme.tier ]

    click_link "ARME"
    assert_selector "button[aria-pressed=true]", text: "Dimensional"
    assert_selector "button[title='Brinco: Have'][aria-pressed=true]"
  end

  test "saying no to the question, then Cancel, changes nothing" do
    click_link "Import a spreadsheet"
    read_the_file @sheet
    dismiss_confirm { click_button "Apply these changes" }
    assert_selector "h1", text: "What the import would change"
    click_link "Cancel"
    assert_selector ".board"
    assert_no_selector "#flash"
    assert_equal [ 1200, 550 ], [ @uno.reload.power_k, @arme.reload.power_k ]
  end

  test "a file that is not the sheet is refused where it was chosen, and another can be chosen" do
    notes = Tempfile.new([ "notes", ".xlsx" ]).tap { |file| file.write("CHAR;TOD") }.tap(&:close)
    click_link "Import a spreadsheet"
    read_the_file notes.path
    assert_selector "[role=alert]", text: "This is not an Excel file (.xlsx) that can be read."
    read_the_file @sheet
    assert_selector "h1", text: "What the import would change"
  end

  test "importing the same file again finds nothing to change" do
    click_link "Import a spreadsheet"
    read_the_file @sheet
    accept_confirm { click_button "Apply these changes" }
    assert_text "Imported: 2 characters changed."
    click_link "Import a spreadsheet"
    read_the_file @sheet
    assert_text "Nothing would change"
    assert_no_button "Apply these changes"
  end

  { "a phone" => 390, "a small phone" => 320 }.each do |name, width|
    test "both pages of the import fit #{name} and can be tapped" do
      on_a_phone(width:) do
        visit new_import_path
        assert_fits "the page that asks for the file"
        read_the_file player_sheet({ name: "UNO", power: "a lot #{"x" * 80}", props: { "Elmo" => "TTTTT", "Anel" => "TTTT-" } }, { name: "ARME" },
                                   { name: "SOMEBODYWITHAVERYLONGNAMEINDEED" })
        assert_selector ".import-problems li"
        find("##{dom_id(@uno, :import)} summary").click
        assert_fits "the look at what would change"
      end
    end
  end

  private
    # Waits for the page that asks for the file: the link to it is followed without reloading, so the field that is
    # found a moment too early belongs to nothing.
    def read_the_file(path)
      assert_selector "h1", text: "Import a spreadsheet"
      assert_selector "form[action='#{import_path}'] input[type=file]"
      attach_file "The sheet, as an Excel file (.xlsx)", path
      click_button "Read the file"
    end

    def assert_fits(page_name)
      overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
      assert_equal 0, overflow, "#{page_name} is wider than the phone"
      assert_empty page.evaluate_script(<<~JS), "too small for a finger on #{page_name}"
        [ ...document.querySelectorAll("main button, main a, main summary, main input[type=file]") ]
          .filter((control) => control.checkVisibility())
          .map((control) => [ control, control.getBoundingClientRect().height ])
          .filter(([ , height ]) => height < 44)
          .map(([ control, height ]) => `${control.textContent.trim() || control.type} ${height}px`)
      JS
    end
end
