require "application_system_test_case"

class LayoutSystemTest < ApplicationSystemTestCase
  PHONES = { "a phone" => 390, "a small phone" => 320 }.freeze

  # PICTURED is the one name with pictures in test/fixtures/files/assets, so every check below runs with an icon on the
  # board and an artwork on the page. That artwork is much taller than it is wide: the shape hardest to fit.
  setup do
    @pictured = create_character(name: "PICTURED", position: 1, power_k: 750, dungeons_done: %w[ calnat ])
    @uno = create_character(name: "UNO", position: 2)
    own(@pictured, Catalog.piece_keys - %w[ mascara asas ])
  end

  test "the title is in the middle of the bar on both screens" do
    each_screen { assert_title_centred }
  end

  test "the icon and the artwork arrive in the browser" do
    visit root_path
    assert_picture_arrived "##{dom_id(@pictured, :card)} .card-icon"
    visit character_path(@pictured)
    assert_picture_arrived ".character-art"
  end

  test "the artwork stays inside its cell" do
    visit character_path(@pictured)
    assert_artwork_inside_its_cell
  end

  # On a wide screen the artwork shares a row with the dungeons and the progress. The gear grid starts below that row,
  # so a tall artwork must not be what decides how tall it is.
  test "a tall artwork does not make its row taller than the cells beside it need" do
    visit character_path(@pictured)
    assert_selector ".character-art"
    row, needed = page.evaluate_script(<<~JS)
      (() => {
        const art = document.querySelector(".character-art").parentElement
        const beside = [ ...art.parentElement.children ].filter((cell) => cell !== art && !cell.matches(".gear"))
        const needs = beside.map((cell) => {
          const lowest = Math.max(...[ ...cell.children ].map((child) => child.getBoundingClientRect().bottom))
          return lowest + parseFloat(getComputedStyle(cell).paddingBottom) - cell.getBoundingClientRect().top
        })
        return [ art.getBoundingClientRect().height, Math.max(...needs) ]
      })()
    JS
    assert_operator needed, :>, 0
    assert_in_delta needed, row, 2
  end

  test "every piece's name fits in its cell of the grid" do
    visit character_path(@pictured)
    assert_piece_names_fit
  end

  # 360px is the narrowest of the common phones: there the chips only fit on two lines because they are closer
  # together than in a wide window. 430px is the widest: there the label would fit beside the chips and squeeze them.
  [ 430, 390, 360 ].each do |width|
    test "on a phone #{width}px wide the Still to do chips take two lines, under their label" do
      on_a_phone(width:) { assert_filter_chips_on_two_lines }
    end
  end

  test "in a wide window the Still to do chips are on one line, beside their label" do
    visit root_path
    assert_selector ".dungeon-filters button", count: Catalog.dungeons.size + 1
    tops = page.evaluate_script(<<~JS)
      [ ...new Set([ ...document.querySelectorAll(".dungeon-filters button") ].map((chip) => Math.round(chip.getBoundingClientRect().top))) ]
    JS
    assert_equal 1, tops.size
  end

  PHONES.each do |name, width|
    test "Tick for several, open and with somebody chosen, fits the screen and can be tapped on #{name}" do
      on_a_phone(width:) do
        visit root_path
        find("details.batch summary").click
        within(".batch-who") { click_button "UNO", exact: true }
        assert_selector ".batch-dungeons button:not([disabled])", count: Catalog.dungeons.size
        assert_button "Clear"
        overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
        assert_equal 0, overflow, "the open strip is wider than the phone"
        assert_empty page.evaluate_script(<<~JS), "too small for a finger"
          [ ...document.querySelectorAll(".batch summary, .batch button") ]
            .filter((control) => control.checkVisibility())
            .map((control) => [ control.textContent.trim(), control.getBoundingClientRect().height ])
            .filter(([ , height ]) => height < 44)
            .map(([ name, height ]) => `${name} ${height}px`)
        JS
      end
    end

    test "every piece's name fits in its cell of the grid on #{name}" do
      on_a_phone(width:) do
        visit character_path(@pictured)
        assert_piece_names_fit
      end
    end

    test "the artwork stays inside its cell on #{name}" do
      on_a_phone(width:) do
        visit character_path(@pictured)
        assert_artwork_inside_its_cell
      end
    end

    test "the title is in the middle of the bar on both screens on #{name}" do
      on_a_phone(width:) { each_screen { assert_title_centred } }
    end

    test "neither screen scrolls sideways on #{name}" do
      on_a_phone(width:) do
        each_screen do |screen|
          overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
          assert_equal 0, overflow, "#{screen} is wider than the phone"
        end
      end
    end

    test "everything to tap is at least 44px tall on #{name}" do
      on_a_phone(width:) do
        each_screen do |screen|
          assert_empty page.evaluate_script(<<~JS), "too small for a finger on #{screen}"
            [ ...document.querySelectorAll("main button, main a, main input:not([type=hidden])") ]
              .filter((control) => control.checkVisibility())
              .map((control) => [ control, (control.closest("label") || control).getBoundingClientRect().height ])
              .filter(([ , height ]) => height < 44)
              .map(([ control, height ]) => `${control.getAttribute("aria-label") || control.textContent.trim() || control.type} ${height}px`)
          JS
        end
      end
    end
  end

  private
    def each_screen
      visit root_path
      assert_selector "[data-board-target=card]", count: 2
      yield "the board"
      visit character_path(@pictured)
      assert_selector ".gear-table"
      yield "the character's page"
    end

    def assert_filter_chips_on_two_lines
      visit root_path
      assert_selector ".dungeon-filters button", count: Catalog.dungeons.size + 1
      label_bottom, tops = page.evaluate_script(<<~JS)
        (() => {
          const tops = [ ...document.querySelectorAll(".dungeon-filters button") ].map((chip) => Math.round(chip.getBoundingClientRect().top))
          return [ Math.round(document.querySelector("#dungeon-filters-label").getBoundingClientRect().bottom), [ ...new Set(tops) ] ]
        })()
      JS
      assert_equal 2, tops.size, "the chips are on #{tops.size} lines"
      assert_operator tops.min, :>=, label_bottom
    end

    # Measures the words themselves against the cell without its padding.
    def assert_piece_names_fit
      assert_selector ".gear-table tbody th", count: Catalog::PIECES.size
      assert_empty page.evaluate_script(<<~JS), "too long for the first column"
        [ ...document.querySelectorAll(".gear-table tbody th") ].flatMap((cell) => {
          const words = document.createRange()
          words.selectNodeContents(cell)
          const style = getComputedStyle(cell)
          const room = cell.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)
          const width = words.getBoundingClientRect().width
          return width > room + 0.5 ? [ `${cell.textContent.trim()} ${width.toFixed(1)}px in ${room}px` ] : []
        })
      JS
    end

    # A lazy picture is fetched after the page is shown, so wait for it instead of looking once.
    def assert_picture_arrived(css)
      picture = find(css)
      width = page.document.synchronize do
        picture.evaluate_script("this.complete ? this.naturalWidth : null") or
          raise Capybara::ElementNotFound, "#{css} has not been fetched"
      end
      assert_operator width, :>, 0, "#{css} was fetched but is not a picture"
    end

    def assert_artwork_inside_its_cell
      assert_selector ".character-art"
      spill, width, height = page.evaluate_script(<<~JS)
        (() => {
          const art = document.querySelector(".character-art").getBoundingClientRect()
          const cell = document.querySelector(".character-art").parentElement.getBoundingClientRect()
          const spill = Math.max(cell.left - art.left, cell.top - art.top, art.right - cell.right, art.bottom - cell.bottom)
          return [ spill, art.width, art.height ]
        })()
      JS
      assert_operator spill, :<=, 0, "the artwork spills #{spill}px out of its cell"
      assert_operator [ width, height ].min, :>=, 150, "the artwork is drawn too small to see: #{width} by #{height}"
    end

    # Measures the words themselves: a heading as wide as the bar is "in the middle" wherever its text sits.
    def assert_title_centred
      middle_of_title, middle_of_window = page.evaluate_script(<<~JS)
        (() => {
          const words = document.createRange()
          words.selectNodeContents(document.querySelector(".top-bar h1, .top-bar .site-title"))
          const { left, right } = words.getBoundingClientRect()
          return [ (left + right) / 2, document.documentElement.clientWidth / 2 ]
        })()
      JS
      assert_in_delta middle_of_window, middle_of_title, 1
    end
end
