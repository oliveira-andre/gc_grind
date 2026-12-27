require "application_system_test_case"

class ReorderSystemTest < ApplicationSystemTestCase
  NAMES = %w[ ELESIS LIRE ARME LASS ].freeze

  setup do
    NAMES.each.with_index(1) { |name, position| create_character(name:, position:) }
    visit root_path
    assert_board NAMES
  end

  test "dragging a card by its handle onto a later one puts it there, and the order is kept" do
    drag "ELESIS", onto: "ARME"
    assert_board %w[ LIRE ARME ELESIS LASS ]
    assert_kept %w[ LIRE ARME ELESIS LASS ]

    visit root_path
    assert_board %w[ LIRE ARME ELESIS LASS ]
  end

  test "dragging a card onto an earlier one puts it there" do
    drag "LASS", onto: "LIRE"
    assert_board %w[ ELESIS LASS LIRE ARME ]
    assert_kept %w[ ELESIS LASS LIRE ARME ]
  end

  test "a card is dragged by its handle only: pulling its name moves nothing" do
    pull find("#{card("ELESIS")} h2"), to: find(card("ARME"))
    assert_board NAMES
    assert_kept NAMES
  end

  test "the arrow keys move the card whose handle has the focus, one place at a time" do
    handle("ELESIS").send_keys(:right)
    assert_board %w[ LIRE ELESIS ARME LASS ]
    page.send_keys(:right) # The handle kept the focus, so the keys go on moving the same card.
    assert_board %w[ LIRE ARME ELESIS LASS ]
    page.send_keys(:left)
    assert_board %w[ LIRE ELESIS ARME LASS ]
    assert_kept %w[ LIRE ELESIS ARME LASS ]
  end

  test "at either end of the board the arrow keys leave the card where it is" do
    handle("ELESIS").send_keys(:left)
    handle("LASS").send_keys(:right)
    assert_board NAMES
    assert_kept NAMES
  end

  # ARME does not match the search, so it is on the board without being shown.
  test "while the board is narrowed a card moves past the hidden ones, and takes its place among all cards" do
    fill_in "Search character", with: "l"
    assert_board %w[ ELESIS LIRE LASS ]

    handle("ELESIS").send_keys(:right, :right)
    assert_board %w[ LIRE LASS ELESIS ]
    assert_kept %w[ LIRE ARME LASS ELESIS ]

    fill_in "Search character", with: ""
    assert_board %w[ LIRE ARME LASS ELESIS ]
  end

  test "a card that was ticked can still be moved" do
    within(card("ELESIS")) { click_button "TOD" }
    assert_selector "#{card("ELESIS")} button[aria-pressed=true]", text: "TOD"
    handle("ELESIS").send_keys(:right)
    assert_board %w[ LIRE ELESIS ARME LASS ]
    assert_kept %w[ LIRE ELESIS ARME LASS ]
  end

  test "a move that gets no answer shows the banner and puts the card back" do
    without_answers do
      handle("ELESIS").send_keys(:right)
      assert_selector "#save-error", text: "Could not save"
      assert_board NAMES
    end
    assert_kept NAMES

    handle("ELESIS").send_keys(:right)
    assert_board %w[ LIRE ELESIS ARME LASS ]
    assert_no_selector "#save-error"
    assert_kept %w[ LIRE ELESIS ARME LASS ]
  end

  # On a phone the cards are stacked and each is about a screen tall, so the finger goes down into the next one. The
  # screen is a tall one, so that the next card is on it whatever stands above the board.
  test "on a phone a finger drags the card by its handle" do
    on_a_phone(height: 1200) do
      visit root_path
      assert_board NAMES
      touch_drag "ELESIS", into: "LIRE"
      assert_board %w[ LIRE ELESIS ARME LASS ]
      assert_kept %w[ LIRE ELESIS ARME LASS ]
    end
  end

  test "several moves made in a row are all kept, in the order they were made" do
    handle("ELESIS").send_keys(:right, :right, :right)
    handle("LIRE").send_keys(:right)
    assert_board %w[ ARME LIRE LASS ELESIS ]
    assert_kept %w[ ARME LIRE LASS ELESIS ]
  end

  test "Back to the initial order asks first, then puts every card back where a new board has it" do
    drag "ELESIS", onto: "ARME"
    handle("LASS").send_keys(:left)
    assert_board %w[ LIRE ARME LASS ELESIS ]
    assert_kept %w[ LIRE ARME LASS ELESIS ]

    accept_confirm("Are you sure you wanna reorder all positions?") { click_button "Back to the initial order" }
    assert_text "The board is back in its initial order."
    assert_board NAMES
    assert_kept NAMES
  end

  test "saying no to going back to the initial order changes nothing" do
    drag "ELESIS", onto: "ARME"
    assert_kept %w[ LIRE ARME ELESIS LASS ]

    dismiss_confirm("Are you sure you wanna reorder all positions?") { click_button "Back to the initial order" }
    page.refresh # A reorder that went through after all would be stored, and announced here.
    assert_board %w[ LIRE ARME ELESIS LASS ]
    assert_no_selector "#flash"
    assert_kept %w[ LIRE ARME ELESIS LASS ]
  end

  test "cards can be moved again after going back to the initial order" do
    drag "ELESIS", onto: "ARME"
    assert_kept %w[ LIRE ARME ELESIS LASS ]
    accept_confirm { click_button "Back to the initial order" }
    assert_board NAMES
    drag "LASS", onto: "LIRE"
    assert_board %w[ ELESIS LASS LIRE ARME ]
    assert_kept %w[ ELESIS LASS LIRE ARME ]
  end

  private
    def card(name) = "##{dom_id(Character.find_by!(name:), :card)}"

    def handle(name) = find("#{card(name)} button[aria-label='Move #{name}']")

    # The names of the cards that are shown, in the order they are on the page. Waits for that order.
    def assert_board(names)
      assert_selector "[data-board-target=card] h2", count: names.size
      page.document.synchronize do
        shown = all("[data-board-target=card] h2").map(&:text)
        raise Capybara::ExpectationNotMet, "the board shows #{shown.inspect}, not #{names.inspect}" unless shown == names
      end
    end

    # A move is saved by a request of its own, which may still be on its way.
    def assert_kept(names)
      page.document.synchronize do
        kept = Character.ordered.pluck(:name)
        raise Capybara::ExpectationNotMet, "the order kept is #{kept.inspect}, not #{names.inspect}" unless kept == names
      end
    end

    def drag(name, onto:)
      pull handle(name), to: find(card(onto))
    end

    # Presses the mouse on one element, carries it to the middle of another in steps as a hand would, and lets go.
    def pull(element, to:)
      steps = centre(element).zip(centre(to)).map { |from, target| (1..8).map { |step| from + (target - from) * step / 8.0 } }
      mouse = page.driver.browser.action.move_to(element.native).click_and_hold
      steps.transpose.each { |x, y| mouse = mouse.move_to_location(x.round, y.round).pause(duration: 0.03) }
      mouse.release.perform
    end

    # The same with a finger, through the browser's own touch input, to a point just inside another card.
    def touch_drag(name, into:)
      from = centre(handle(name))
      target = [ from.first, find(card(into)).evaluate_script("this.getBoundingClientRect().top") + 60 ]
      touch = ->(type, x, y) do
        points = type == "touchEnd" ? [] : [ { x: x.round, y: y.round } ]
        execute_cdp("Input.dispatchTouchEvent", type:, touchPoints: points)
        sleep 0.03
      end

      touch.call("touchStart", *from)
      (1..10).each { |step| touch.call("touchMove", *from.zip(target).map { |a, b| a + (b - a) * step / 10.0 }) }
      touch.call("touchEnd", *target)
    end

    def centre(element)
      box = element.evaluate_script("(({ left, top, width, height }) => [ left + width / 2, top + height / 2 ])(this.getBoundingClientRect())")
      box.map(&:to_f)
    end
end
