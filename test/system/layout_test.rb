require "application_system_test_case"

class LayoutSystemTest < ApplicationSystemTestCase
  PHONES = { "a phone" => 390, "a small phone" => 320 }.freeze

  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, dungeons_done: %w[ calnat ])
    @uno = create_character(name: "UNO", position: 2)
    own(@ereb, Catalog.piece_keys - %w[ mascara asas ])
  end

  test "the title is in the middle of the bar on both screens" do
    each_screen { assert_title_centred }
  end

  PHONES.each do |name, width|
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
      visit character_path(@ereb)
      assert_selector ".gear-table"
      yield "the character's page"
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
