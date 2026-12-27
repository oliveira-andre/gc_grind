require "application_system_test_case"

class CharacterPageSystemTest < ApplicationSystemTestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750)
    @uno = create_character(name: "UNO", position: 2)
  end

  def details = "##{dom_id(@ereb, :details)}"

  test "opening a character from the board and walking to the next one" do
    visit root_path
    click_link "EREB"
    assert_selector "h1", text: "EREB"
    click_link "UNO"
    assert_selector "h1", text: "UNO"
    click_link "GC Grind"
    assert_selector "[data-board-target=card]", count: 2
  end

  test "going back to the board shows what was ticked on the character's page" do
    visit root_path
    click_link "EREB"
    click_button "TOD"
    assert_selector "##{dom_id(@ereb, :dungeons)} button[aria-pressed=true]", text: "TOD"
    click_button "Elmo: Have"
    assert_ticked "Elmo: Have"
    page.go_back
    assert_selector "#summary [data-stat=daily]", text: "3/4"
    within("##{dom_id(@ereb, :card)}") do
      assert_selector "button[aria-pressed=true]", text: "TOD"
      assert_text "1/17"
    end
  end

  test "going back to a character's page shows what was ticked on the board" do
    visit character_path(@ereb)
    click_link "GC Grind"
    within("##{dom_id(@ereb, :card)}") do
      click_button "TOD"
      assert_selector "button[aria-pressed=true]", text: "TOD"
    end
    page.go_back
    assert_selector "h1", text: "EREB"
    assert_selector "##{dom_id(@ereb, :dungeons)} button[aria-pressed=true]", text: "TOD"
  end

  test "Infinite Cycle is ticked and unticked on its own, beside Infinito 3+" do
    visit character_path(@ereb)
    click_button "Infinite Cycle"
    assert_selector "#{details} button[aria-pressed=true]", text: "Infinite Cycle"
    assert_selector "#{details} button[aria-pressed=false]", text: "3+"
    assert_equal [ false, true ], [ @ereb.reload.infinito_3, @ereb.infinite_cycle ]
    click_button "Infinite Cycle"
    assert_selector "#{details} button[aria-pressed=false]", text: "Infinite Cycle"
    assert_not @ereb.reload.infinite_cycle
  end

  test "power saves when the field is left, and the board shows it" do
    visit character_path(@ereb)
    wait_for_rerender(details) do
      fill_in "Power", with: "800"
      find("h1").click
    end
    assert_equal 800, @ereb.reload.power_k
    click_link "GC Grind"
    assert_selector "##{dom_id(@ereb, :card)}", text: "800K"
  end

  test "a bad power is refused with a message and the old value comes back" do
    visit character_path(@ereb)
    fill_in "Power", with: "-5"
    find("h1").click
    assert_selector "#{details} [role=alert]", text: "Power"
    assert_field "Power", with: "750"
    assert_equal 750, @ereb.reload.power_k
  end

  test "a number that could not be saved gives way to the stored one" do
    visit character_path(@ereb)
    without_answers do
      fill_in "Power", with: "800"
      find("h1").click
      assert_selector "#save-error", text: "Could not save"
      assert_field "Power", with: "750"
      fill_in "Frag Infinito", with: "7\n"
      assert_field "Frag Infinito", with: ""
    end

    click_button "TOD"
    assert_no_selector "#save-error"
    assert_field "Power", with: "750"
    assert_equal [ 750, nil ], [ @ereb.reload.power_k, @ereb.frag_infinito ]

    wait_for_rerender(details) do
      fill_in "Power", with: "800"
      find("h1").click
    end
    assert_equal 800, @ereb.reload.power_k
  end

  test "a number being typed when the save of an earlier one fails is left alone" do
    visit character_path(@ereb)
    without_answers do
      fill_in "Power", with: "800"
      page.execute_script(<<~JS, find_field("Power"))
        const field = arguments[0]
        field.form.addEventListener("turbo:fetch-request-error", () => field.value = "8001")
      JS
      find_field("Power").send_keys(:enter)
      assert_selector "#save-error", text: "Could not save"
      assert_field "Power", with: "8001"
    end
  end

  test "ticks on the page save at once" do
    visit character_path(@ereb)
    click_button "Renak"
    assert_selector "button[aria-pressed=true]", text: "Renak"
    click_button "Em progresso"
    assert_selector "button[aria-pressed=true]", text: "Em progresso"
    click_button "Dimensional"
    assert_selector "button[aria-pressed=true]", text: "Dimensional"
    assert_selector "button[aria-pressed=false]", text: "Em progresso"
    click_button "TOD"
    assert_selector "##{dom_id(@ereb, :dungeons)} button[aria-pressed=true]", text: "TOD"
    @ereb.reload
    assert_equal [ %w[ renak ], "dimensional", %w[ tod ] ], [ @ereb.titles, @ereb.tier, @ereb.dungeons_done ]
  end

  test "enter saves too" do
    visit character_path(@ereb)
    wait_for_rerender(details) { fill_in "Frag Infinito", with: "7\n" }
    assert_equal 7, @ereb.reload.frag_infinito
  end

  test "text a number field cannot read is refused instead of clearing the number" do
    @ereb.update!(frag_infinito: 7)
    visit character_path(@ereb)
    find_field("Frag Infinito").send_keys("e")
    find("h1").click
    assert_selector "#{details} [role=alert]", text: "Frag Infinito"
    assert_field "Frag Infinito", with: "7"
    assert_equal 7, @ereb.reload.frag_infinito
  end

  test "leaving a changed number by clicking a tick saves both" do
    visit character_path(@ereb)
    fill_in "Power", with: "800"
    button = find_button("Renak")
    page.driver.browser.action.move_to(button.native).click_and_hold.perform
    assert_selector "#{details} input[value='800']"
    page.driver.browser.action.release.perform
    assert_selector "button[aria-pressed=true]", text: "Renak"
    @ereb.reload
    assert_equal [ 800, %w[ renak ] ], [ @ereb.power_k, @ereb.titles ]
  end

  test "typing in one number is not disturbed by the save of the other" do
    visit character_path(@ereb)
    fill_in "Power", with: "800"
    find_field("Power").send_keys(:tab)
    "12345".each_char do |digit|
      page.driver.browser.switch_to.active_element.send_keys(digit)
      sleep 0.08
    end
    assert_field "Frag Infinito", with: "12345"
    wait_for_rerender(details) { find("h1").click }
    assert_field "Frag Infinito", with: "12345"
    assert_equal [ 800, 12345 ], [ @ereb.reload.power_k, @ereb.frag_infinito ]
  end

  test "a bad number followed at once by a tick gives the message and saves the tick" do
    visit character_path(@ereb)
    fill_in "Power", with: "-5"
    click_button "Renak"
    assert_bad_power_refused_and_renak_saved
  end

  test "a bad number followed by a slow click on a tick gives the message and saves the tick" do
    visit character_path(@ereb)
    fill_in "Power", with: "-5"
    page.driver.browser.action.move_to(find_button("Renak").native)
      .click_and_hold.pause(duration: 0.1).release.perform
    assert_bad_power_refused_and_renak_saved
  end

  test "gear and prop ticks save at once and reach the board" do
    visit character_path(@ereb)
    click_button "Elmo: Have"
    assert_selector "button[title='Elmo: Have'][aria-pressed=true]"
    click_button "Elmo: Ataque"
    assert_selector "button[title='Elmo: Ataque'][aria-pressed=true]"
    assert_selector "##{dom_id(@ereb, :gear)}", text: "1/72"
    click_link "GC Grind"
    assert_selector "##{dom_id(@ereb, :card)}", text: "1/17"
    assert_selector "##{dom_id(@ereb, :card)}", text: "1/72"
  end

  FOUR_PROPS = %w[ acerto_critico dano_critico ataque ataque_especial ].freeze

  test "Colar and Tornozeleira are ticked as owned, count in the gear and have no props" do
    visit character_path(@ereb)
    click_button "Colar: Have"
    click_button "Tornozeleira: Have"
    assert_ticked "Colar: Have", "Tornozeleira: Have"
    assert_selector "##{dom_id(@ereb, :gear)}", text: "2/17"
    assert_selector "##{dom_id(@ereb, :gear)}", text: "0/72"
    %w[ colar tornozeleira ].each { |kind| assert_selector "##{dom_id(piece(kind))} button", count: 1 }
    assert_equal [ true, true ], %w[ colar tornozeleira ].map { |kind| piece(kind).owned }
  end

  test "a piece with its 5 props is at 100% and takes no more until one is unticked; MP can take its place" do
    set_props(@ereb, "elmo", FOUR_PROPS)
    visit character_path(@ereb)
    assert_selector "##{dom_id(@ereb, :gear)} button[disabled]", count: 0
    click_button "Elmo: Back Attack"
    assert_ticked "Elmo: Back Attack"
    assert_selector "##{dom_id(piece("elmo"))}.piece-complete .piece-count", text: "5/5"
    assert_selector "button[aria-label='Elmo: MP'][disabled][aria-pressed=false]"
    assert_selector "##{dom_id(@ereb, :gear)} button[disabled]", count: 1

    click_button "Elmo: Back Attack"
    assert_selector "button[aria-label='Elmo: MP']:not([disabled])"
    click_button "Elmo: MP"
    assert_ticked "Elmo: MP"
    assert_selector "button[aria-label='Elmo: Back Attack'][disabled][aria-pressed=false]"
    assert_selector "##{dom_id(piece("elmo"))}.piece-complete .piece-count", text: "5/5"
    assert_selector "##{dom_id(@ereb, :gear)}", text: "5/72"
    assert_equal (FOUR_PROPS + %w[ mp ]).sort, piece("elmo").props.sort
  end

  test "Anel is at 100% with 4 props, MP among them or not" do
    set_props(@ereb, "anel", %w[ acerto_critico dano_critico ataque ])
    visit character_path(@ereb)
    click_button "Anel: MP"
    assert_ticked "Anel: MP"
    assert_selector "##{dom_id(piece("anel"))}.piece-complete .piece-count", text: "4/4"
    assert_selector "button[aria-label='Anel: Ataque Especial'][disabled]"
  end

  test "a tick the piece has no room for is refused with the reason, and the grid shows what is stored" do
    set_props(@ereb, "elmo", FOUR_PROPS)
    visit character_path(@ereb)
    piece("elmo").toggle_prop!("back_attack", on: true) # Ticked on another screen since this page was loaded.
    click_button "Elmo: MP"
    assert_selector "##{dom_id(@ereb, :gear)} [role=alert]",
                    text: "Not saved: Elmo already holds 5 props, untick one first."
    assert_ticked "Elmo: Back Attack"
    assert_selector "button[aria-label='Elmo: MP'][disabled][aria-pressed=false]"
    assert_equal (FOUR_PROPS + %w[ back_attack ]).sort, piece("elmo").props.sort

    click_button "Elmo: Ataque"
    assert_selector "button[aria-label='Elmo: Ataque'][aria-pressed=false]"
    assert_no_selector "##{dom_id(@ereb, :gear)} [role=alert]"
  end

  test "two props clicked one right after the other are both saved" do
    visit character_path(@ereb)
    click_button "Elmo: Ataque"
    click_button "Elmo: Dano Crítico"
    assert_ticked "Elmo: Ataque", "Elmo: Dano Crítico"
    assert_equal %w[ ataque dano_critico ], piece("elmo").props.sort
  end

  test "a piece and a prop on another row clicked one right after the other are both saved" do
    visit character_path(@ereb)
    click_button "Elmo: Have"
    click_button "Anel: Ataque"
    assert_ticked "Elmo: Have", "Anel: Ataque"
    assert_equal [ true, %w[ ataque ] ], [ piece("elmo").owned, piece("anel").props ]
  end

  test "a cell pressed before the reply to another tick and released after it is saved" do
    visit character_path(@ereb)
    page.driver.browser.action.move_to(find_button("Cota: Ataque").native).click_and_hold.perform
    find_button("Elmo: Ataque").execute_script("this.click()") # The mouse is busy holding the other cell.
    assert_ticked "Elmo: Ataque"
    page.driver.browser.action.release.perform
    assert_ticked "Elmo: Ataque", "Cota: Ataque"
    assert_equal [ %w[ ataque ], %w[ ataque ] ], [ piece("elmo").props, piece("cota").props ]
  end

  test "on a phone the grid scrolls sideways inside its own box and the page does not" do
    on_a_phone do
      visit character_path(@ereb)
      assert_selector ".gear-scroll"
      page_overflow, grid_overflow = page.evaluate_script(<<~JS)
        [ document.documentElement, document.querySelector(".gear-scroll") ].map((box) => box.scrollWidth - box.clientWidth)
      JS
      assert_equal 0, page_overflow
      assert_operator grid_overflow, :>, 0
    end
  end

  test "nothing in the grid covers the save-failure banner" do
    visit character_path(@ereb)
    assert_banner_on_top_of_the_grid
  end

  test "nothing in the grid covers the save-failure banner on a phone" do
    on_a_phone do
      visit character_path(@ereb)
      assert_banner_on_top_of_the_grid
    end
  end

  test "a focused option does not cover the save-failure banner" do
    page.current_window.resize_to(1400, 400)
    visit character_path(@ereb)
    show_save_error
    page.execute_script(<<~JS)
      const option = document.querySelector(".option")
      option.focus({ focusVisible: true })
      const banner = document.querySelector("#save-error").getBoundingClientRect()
      window.scrollBy(0, option.getBoundingClientRect().top - banner.top)
    JS
    assert_selector ".option:focus-visible"
    assert_banner_uncovered over: ".option:focus-visible"
  ensure
    page.current_window.resize_to(1400, 1000)
  end

  private
    def piece(kind) = @ereb.pieces.find_by!(kind:)

    def assert_ticked(*names)
      names.each { |name| assert_selector "button[title='#{name}'][aria-pressed=true]" }
    end

    def show_save_error
      page.execute_script("document.dispatchEvent(new CustomEvent('turbo:fetch-request-error', { bubbles: true }))")
      assert_selector "#save-error", text: "Could not save"
    end

    def assert_banner_on_top_of_the_grid
      show_save_error
      page.execute_script("document.querySelector('.gear-table tbody tr:nth-child(12)').scrollIntoView({ block: 'end' })")
      assert_banner_uncovered over: ".gear-table tbody th"
    end

    # Looks at points all over the banner, both edges included. One of the elements matching over: must be behind it.
    def assert_banner_uncovered(over:)
      behind, covering = page.evaluate_script(<<~JS, over)
        ((over) => {
          const banner = document.querySelector("#save-error")
          const { left, right, top, height } = banner.getBoundingClientRect()
          const behind = new Set(), covering = new Set()
          for (const y of [ 0.25, 0.5, 0.75 ].map((part) => top + height * part)) {
            for (let x = left + 1; x < right + 9; x += 10) {
              const stack = document.elementsFromPoint(Math.min(x, right - 1), y)
              if (stack.some((element) => element.matches(over))) behind.add(over)
              if (!banner.contains(stack[0])) covering.add(`${stack[0].tagName} ${stack[0].textContent.trim()}`)
            }
          }
          return [ [ ...behind ], [ ...covering ] ]
        })(arguments[0])
      JS
      assert_equal [ over ], behind, "nothing to cover the banner here, so this proves nothing"
      assert_empty covering, "covers the banner"
    end

    def assert_bad_power_refused_and_renak_saved
      assert_selector "button[aria-pressed=true]", text: "Renak"
      assert_selector "[role=alert]", text: "Power must be a whole number from 0 to 99999"
      assert_field "Power", with: "750"
      assert_equal [ 750, %w[ renak ] ], [ @ereb.reload.power_k, @ereb.titles ]
    end
end
