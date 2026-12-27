require "test_helper"

class CharacterPageTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, tier: "caos", titles: %w[ vazio_1 ])
    @uno = create_character(name: "UNO", position: 2)
    @iris = create_character(name: "IRIS", position: 3)
  end

  def save(attributes) = patch(character_path(@ereb), params: { character: attributes }, as: :turbo_stream)

  test "the page shows the character, its neighbours and the title that leads back to the board" do
    get character_path(@uno)
    assert_response :success
    assert_select "h1", text: "UNO"
    assert_select "a[href=?]", character_path(@ereb), text: /EREB/
    assert_select "a[href=?]", character_path(@iris), text: /IRIS/
    assert_select "header a[href=?]", root_path, text: "GC Grind"
    assert_select "##{dom_id(@uno, :dungeons)} [data-period=daily] button", 2
    assert_select "##{dom_id(@uno, :details)}"
  end

  test "the first character has no previous and the last has no next" do
    get character_path(@ereb)
    assert_select "a[href=?]", character_path(@iris), 0
    get character_path(@iris)
    assert_select "a[href=?]", character_path(@ereb), 0
  end

  test "the card's name links to the page" do
    get root_path
    assert_select "##{dom_id(@ereb, :card)} h2 a[href=?]", character_path(@ereb), text: "EREB"
  end

  test "the details show what is stored" do
    get character_path(@ereb)
    assert_select "##{dom_id(@ereb, :details)}" do
      assert_select "input[name='character[power_k]'][value='750']"
      assert_select "#tier-label", text: "Brinco/Piercing"
      assert_equal [ "Falta", "Em progresso", "Épicos", "Dimensional", "Caos" ],
        css_select("[aria-labelledby=tier-label] button").map { |button| button.text.strip }
      assert_select "button[aria-pressed=true]", text: "Caos"
      assert_select "button[aria-pressed=false]", text: "Dimensional"
      assert_select "button[aria-pressed=true]", text: "Vazio 1"
      assert_select "button[aria-pressed=false]", text: "Renak"
    end
  end

  test "saving power" do
    save(power_k: "800")
    assert_response :success
    assert_equal 800, @ereb.reload.power_k
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :details)
  end

  test "a bad power is refused, says why, and the old value stays" do
    [ "-5", "12.5", "abc", "", "99999999999" ].each do |bad|
      save(power_k: bad)
      assert_response :unprocessable_content, bad.inspect
      assert_equal 750, @ereb.reload.power_k
      assert_includes response.body, 'role="alert"'
      assert_includes response.body, "Power"
      assert_includes response.body, 'value="750"'
    end
  end

  test "frag infinito takes a whole number or nothing" do
    save(frag_infinito: "7")
    assert_equal 7, @ereb.reload.frag_infinito
    save(frag_infinito: "")
    assert_nil @ereb.reload.frag_infinito
    save(frag_infinito: "-1")
    assert_response :unprocessable_content
    assert_nil @ereb.reload.frag_infinito
  end

  test "tier, infinito 3+ and missões" do
    Catalog.tier_keys.each do |tier|
      save(tier:)
      assert_equal tier, @ereb.reload.tier
    end
    save(tier: "dimensional")
    save(infinito_3: "true")
    save(cristais_missoes: "true")
    assert_equal [ "dimensional", true, true ],
      [ @ereb.reload.tier, @ereb.infinito_3, @ereb.cristais_missoes ]
    [ "mitico", "lendario" ].each do |gone|
      save(tier: gone)
      assert_response :unprocessable_content
    end
    assert_equal "dimensional", @ereb.reload.tier
  end

  test "infinite cycle is saved apart from infinito 3+" do
    save(infinite_cycle: "true")
    assert_response :success
    assert_equal [ false, true ], [ @ereb.reload.infinito_3, @ereb.infinite_cycle ]
    save(infinito_3: "true")
    save(infinite_cycle: "false")
    assert_equal [ true, false ], [ @ereb.reload.infinito_3, @ereb.infinite_cycle ]
  end

  test "the page offers 3+ and Infinite Cycle, each asking for the opposite of what is stored" do
    @ereb.update!(infinito_3: true)
    get character_path(@ereb)
    assert_select "form:has(input[name='character[infinito_3]'][value=false]) button[aria-pressed=true]", text: "3+"
    assert_select "form:has(input[name='character[infinite_cycle]'][value=true]) button[aria-pressed=false]",
                  text: "Infinite Cycle"
  end

  test "fields that are not on the page cannot be changed through it" do
    save(name: "HACK", position: 9, dungeons_done: [ "tod" ], titles: [ "renak" ])
    @ereb.reload
    assert_equal [ "EREB", 1, [], %w[ vazio_1 ] ], [ @ereb.name, @ereb.position, @ereb.dungeons_done, @ereb.titles ]
  end

  test "ticking a title" do
    post toggle_title_character_path(@ereb, key: "renak"), as: :turbo_stream
    assert_response :success
    assert @ereb.reload.title?("renak")
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :details)
  end

  test "a title tick that says what it wants is set, not flipped" do
    2.times { post toggle_title_character_path(@ereb, key: "renak"), params: { on: "true" }, as: :turbo_stream }
    assert_response :success
    assert @ereb.reload.title?("renak")
    2.times { post toggle_title_character_path(@ereb, key: "renak"), params: { on: "false" }, as: :turbo_stream }
    assert_not @ereb.reload.title?("renak")
  end

  test "each title button asks for the opposite of what it shows" do
    get character_path(@ereb)
    assert_select "form[action$='/renak/toggle'] input[name=on][value=true]"
    assert_select "form[action$='/vazio_1/toggle'] input[name=on][value=false]"
  end

  test "stored keys that left the lists break neither the pages nor the ticks" do
    @ereb.update_columns(dungeons_done: %w[ calnat old_raid ], titles: %w[ vazio_1 campeao ], tier: "mitico")
    elmo, cota = @ereb.pieces.where(kind: %w[ elmo cota ]).order(:id)
    elmo.update_columns(kind: "cinto", owned: true, props: %w[ ataque ])
    cota.update_columns(props: %w[ ataque lifesteal ])

    [ root_path, character_path(@ereb) ].each do |path|
      get path
      assert_response :success, path
    end
    [ toggle_dungeon_character_path(@ereb, key: "tod"), toggle_title_character_path(@ereb, key: "renak"),
      toggle_owned_piece_path(cota), toggle_prop_piece_path(cota, key: "dano_critico") ].each do |path|
      post path, params: { on: "true" }, as: :turbo_stream
      assert_response :success, path
    end
    save(power_k: "800")
    assert_response :success

    @ereb.reload
    assert_equal [ %w[ calnat old_raid tod ], %w[ vazio_1 campeao renak ], "mitico", 800 ],
      [ @ereb.dungeons_done, @ereb.titles, @ereb.tier, @ereb.power_k ]
    assert_equal [ true, %w[ ataque lifesteal dano_critico ] ], [ cota.reload.owned, cota.props ]
  end

  test "a title that is not in the lists is refused" do
    post toggle_title_character_path(@ereb, key: "campeao"), as: :turbo_stream
    assert_response :not_found
    assert_equal %w[ vazio_1 ], @ereb.reload.titles
  end

  test "a dungeon tick also re-renders the page's dungeons" do
    post toggle_dungeon_character_path(@ereb, key: "tod"), as: :turbo_stream
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :dungeons)
  end

  test "a character that does not exist is a 404" do
    get character_path(id: 0)
    assert_response :not_found
  end
end
