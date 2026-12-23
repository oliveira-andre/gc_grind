# GC Grind Character Tracker Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A local Rails app that replaces the player's Grand Chase spreadsheet: one card per character, search, instant-save editing of power, gear and props, and three dungeon resets (daily, weekly, all) that touch nothing else. Plus a dev container like `devcine`'s.

**Architecture:** The lists (dungeons, pieces, props, titles, tiers) live in one Ruby file, `Catalog`. Two tables hold progress: `characters` (scalars plus two Postgres string-array columns, `dungeons_done` and `titles`) and `pieces` (one row per character per piece, with `owned` and a `props` string array). Rails renders everything; each tick is a `button_to` POST answered with Turbo Streams that replace only the changed regions; search and filter are a Stimulus controller over the rendered cards.

**Tech Stack:** Rails 8.1.4, Ruby 3.4.7, PostgreSQL, Turbo + Stimulus via importmap, plain CSS via Propshaft, Minitest + Capybara/Selenium. Docker Compose for the dev container.

**Spec:** `docs/superpowers/specs/2026-12-23-character-tracker-design.md`. Read it first. Its appendix (A1 to A4) is the import data.

## Global Constraints

- No new gems, no Node build step, no CSS framework. Use what the repo has.
- Game labels are Portuguese exactly as in `Catalog` (Task 1). Buttons and headings are English.
- Every edit saves at once. There is no Save button anywhere.
- Reset code writes only `characters.dungeons_done`. Nothing else may write to more than one character.
- Totals shown in the app come from `Catalog` and the number of characters, never from literals like 72, 125 or 1800 in app code. (Tests may use the literals.)
- Seeds only create characters that do not exist. They never change an existing one.
- No login. `config/database.yml`, `Dockerfile` (root), `config/deploy.yml` and `.kamal/` are not touched.
- No game artwork. Cards are text.
- `bin/rubocop` must pass (rails-omakase: double quotes, spaces inside array brackets, e.g. `[ 1, 2 ]` and `%w[ a b ]`).
- Git: the repo has no commits yet. Task 1 makes the initial commit on `main` and creates the branch `character-tracker`. Every task ends with a commit on that branch.
- State is never shown by colour alone: a done chip and a ticked cell also carry `aria-pressed="true"` and a visible mark.
- Look (direction, not pixel spec): dark, dense, readable from a second monitor. Starting tokens: background `#0f1115`, surface `#181b22`, border `#2a2f3a`, text `#e6e8ee`, muted `#9aa3b2`, done `#3ecf8e`, missing `#f5a524`, danger `#f0616d`; `system-ui` font; cards in `grid-template-columns: repeat(auto-fill, minmax(300px, 1fr))`.

### DOM contract

Tests, Turbo Streams and Stimulus all rely on these. `dom_id` is Rails' helper.

| Element | Selector |
|---|---|
| Account summary | `#summary`, stats `[data-stat=daily]`, `[data-stat=weekly]`, `[data-stat=props]`, `[data-stat=pieces]` |
| Card | `#<dom_id(character, :card)>` (e.g. `#card_character_7`), also `[data-board-target=card]`, `data-name` (lower-case name), `data-left` (dungeons left, daily + weekly) |
| Dungeon group | `[data-period=daily]`, `[data-period=weekly]` |
| Page regions | `#<dom_id(character, :dungeons)>`, `#<dom_id(character, :details)>`, `#<dom_id(character, :gear)>` |
| Piece row | `#<dom_id(piece)>` (e.g. `#piece_31`) |
| Any tick | a `<button>` with `aria-pressed="true"` or `"false"` |
| Flash | `#flash`; save failure banner `#save-error` |

### Routes (final shape; each task adds its part)

```ruby
root "characters#index"
resources :characters, only: %i[ show update ] do
  member do
    post "dungeons/:key/toggle", action: :toggle_dungeon, as: :toggle_dungeon
    post "titles/:key/toggle", action: :toggle_title, as: :toggle_title
  end
end
resources :pieces, only: [] do
  member do
    post "owned/toggle", action: :toggle_owned, as: :toggle_owned
    post "props/:key/toggle", action: :toggle_prop, as: :toggle_prop
  end
end
resources :resets, only: :create
```

## File Structure

| File | Responsibility |
|---|---|
| `app/models/catalog.rb` | The lists: dungeons (with period), pieces, props, titles, tiers |
| `app/models/character.rb` | One character: validation, list toggles, counts, neighbours |
| `app/models/piece.rb` | One gear piece of one character: owned, props |
| `app/models/account_summary.rb` | Totals across characters |
| `app/models/dungeon_reset.rb` | The three resets. The only multi-character write |
| `app/controllers/characters_controller.rb` | Board, character page, scalar edits, dungeon and title ticks |
| `app/controllers/pieces_controller.rb` | Owned and prop ticks |
| `app/controllers/resets_controller.rb` | Runs a reset, redirects to the board |
| `app/helpers/resets_helper.rb` | Confirmation and notice copy |
| `app/views/characters/` | `index`, `show`, partials `_summary`, `_card`, `_dungeons`, `_resets`, `_details`, `_gear`, streams `toggle_dungeon`, `details` |
| `app/views/pieces/gear.turbo_stream.erb` | Re-renders the gear region |
| `app/javascript/controllers/` | `board_controller.js` (search, filter), `save_status_controller.js` (failure banner), `autosave_controller.js` (submit on change) |
| `app/assets/stylesheets/` | `application.css` (tokens, base, chips, buttons), `board.css`, `character.css` |
| `db/seeds.rb`, `db/seeds/characters.yml` | Starting data from the sheet |
| `.devcontainers/` | `Dockerfile`, `docker-compose.yml`, `devcontainer.json` |
| `test/` | `models/`, `controllers/`, `system/`, helpers in `test_helper.rb` and `application_system_test_case.rb` |

## Review Focus

Inputs and failure modes the spec implies without spelling out. Each has a test in the task named.

1. **Two ticks in quick succession on the same character or piece.** The lists are array columns, so two overlapping requests can overwrite each other. Both must be saved. (Task 2, stale-copy tests.)
2. **Bad numbers in Power and Frag Infinito:** empty, negative, decimal, text, absurdly large. Refused with a message, old value kept, never a 500. (Task 2 and Task 8.)
3. **The test suite pointed at real progress.** A run that reaches another environment (`bin/rails test -e development`, or a test file run directly with `RAILS_ENV=development`), or a run after the CI seed step left 25 characters in the test database. Tests must refuse the first and survive the second. Plain `RAILS_ENV=development bin/rails test` is already safe: Rails 8.1's runner forces the test environment. (Task 1 guard, Task 2 wipe.)
4. **Keys that are not in the lists.** A stored key whose dungeon, prop or piece was later removed is ignored in every count and never an error; a request carrying an unknown key is refused and stores nothing. (Tasks 3, 5, 8, 9.)
5. **Search that is still on when a card re-renders.** Stray spaces, mixed case, no match, and a tick on a card while a search is active must leave the search text and the hidden cards as they were. (Task 6.)

---

### Task 1: Baseline and the lists

**Files:**
- Create: `app/models/catalog.rb`
- Modify: `test/test_helper.rb`
- Test: `test/models/catalog_test.rb`

**Interfaces:**
- Produces:

```ruby
module Catalog
  Dungeon = Data.define(:key, :label, :period)        # period: :daily or :weekly
  Piece   = Data.define(:key, :label, :without_props) # prop keys that do not exist on this piece
  Entry   = Data.define(:key, :label)                 # props, titles, tiers

  PERIODS  = %i[ daily weekly ].freeze
  DUNGEONS, PIECES, PROPS, TITLES, TIERS              # frozen arrays in display order

  def self.dungeons(period = nil)      # -> Array<Dungeon>, all when nil
  def self.dungeon_keys(period = nil)  # -> Array<String>
  def self.dungeon(key)                # -> Dungeon or nil
  def self.piece(key)                  # -> Piece or nil
  def self.piece_keys                  # -> Array<String>
  def self.props_for(piece_key)        # -> Array<Entry>, [] for an unknown piece
  def self.prop_keys_for(piece_key)    # -> Array<String>
  def self.props_per_character         # -> Integer
  def self.title_keys                  # -> Array<String>
  def self.tier_keys                   # -> Array<String>
end
```

Exact keys and labels, in order:

| List | key => label |
|---|---|
| Dungeons, daily | `tod` => TOD, `calnat` => Calnat |
| Dungeons, weekly | `ilusoes` => Ilusões, `void_123` => Void 1/2/3, `void_4` => Void 4 |
| Pieces | `elmo` Elmo, `cota` Cota, `calca` Calça, `luva` Luva, `bota` Bota, `capa` Capa, `arma` Arma, `diadema` Diadema, `mascara` Máscara, `asas` Asas, `facas` Facas, `escudo` Escudo, `anel` Anel, `brinco` Brinco, `piercing` Piercing |
| Props | `acerto_critico` Acerto Crítico, `dano_critico` Dano Crítico, `ataque` Ataque, `ataque_especial` Ataque Especial, `back_attack` Back Attack |
| Titles | `renak` Renak, `incubadora` Incubadora, `harkyon` Harkyon, `vazio_1` Vazio 1 |
| Tiers | `falta` Falta, `lendario` Lendário, `caos` Caos |

`anel`, `brinco` and `piercing` have `without_props: [ "back_attack" ]`; every other piece has `[]`.

- [ ] **Step 1: Initial commit and branch**

```bash
git check-ignore config/master.key   # must print the path (it is ignored)
git add -A
git commit -m "Initial commit: generated Rails 8.1 app, tracker design and plan"
git switch -c character-tracker
```

- [ ] **Step 2: Create the databases**

Run: `bin/rails db:prepare`
Expected: creates `gc_grind_development` and `gc_grind_test` without error.

- [ ] **Step 3: Make tests refuse any environment but test**

In `test/test_helper.rb`, directly after `require_relative "../config/environment"`:

```ruby
abort "Tests must run in the test environment (got #{Rails.env}). Refusing to touch this database." unless Rails.env.test?
```

- [ ] **Step 4: Write the failing test** in `test/models/catalog_test.rb`

```ruby
require "test_helper"

class CatalogTest < ActiveSupport::TestCase
  test "dungeons are split into daily and weekly, in sheet order" do
    assert_equal %w[ tod calnat ], Catalog.dungeon_keys(:daily)
    assert_equal %w[ ilusoes void_123 void_4 ], Catalog.dungeon_keys(:weekly)
    assert_equal %w[ tod calnat ilusoes void_123 void_4 ], Catalog.dungeon_keys
    assert_equal [ "TOD", "Calnat", "Ilusões", "Void 1/2/3", "Void 4" ], Catalog.dungeons.map(&:label)
    assert_equal :weekly, Catalog.dungeon("void_4").period
  end

  test "fifteen pieces in the order of the props tab" do
    assert_equal %w[ elmo cota calca luva bota capa arma diadema mascara asas facas escudo anel brinco piercing ],
      Catalog.piece_keys
    assert_equal "Máscara", Catalog.piece("mascara").label
    assert_equal "Calça", Catalog.piece("calca").label
  end

  test "back attack does not exist on anel, brinco and piercing" do
    assert_equal %w[ acerto_critico dano_critico ataque ataque_especial back_attack ], Catalog.prop_keys_for("elmo")
    %w[ anel brinco piercing ].each do |key|
      assert_equal %w[ acerto_critico dano_critico ataque ataque_especial ], Catalog.prop_keys_for(key)
    end
    assert_equal 72, Catalog.props_per_character
  end

  test "titles and tiers" do
    assert_equal %w[ renak incubadora harkyon vazio_1 ], Catalog.title_keys
    assert_equal %w[ falta lendario caos ], Catalog.tier_keys
    assert_equal "Lendário", Catalog::TIERS.find { |tier| tier.key == "lendario" }.label
  end

  test "unknown keys are nil or empty, never an error" do
    assert_nil Catalog.dungeon("void_9")
    assert_nil Catalog.piece("cinto")
    assert_equal [], Catalog.prop_keys_for("cinto")
  end
end
```

- [ ] **Step 5: Run it and see it fail**

Run: `bin/rails test test/models/catalog_test.rb`
Expected: FAIL, `uninitialized constant Catalog`.

- [ ] **Step 6: Implement `Catalog`** in `app/models/catalog.rb` with the interface and values above. Plain frozen constants and module methods; no database.

- [ ] **Step 7: Run it and see it pass**

Run: `bin/rails test test/models/catalog_test.rb`
Expected: 5 runs, 0 failures.

- [ ] **Step 8: Check the guard**

Run: `bin/rails test test/models/catalog_test.rb -e development; echo "exit=$?"`
Expected: the abort message from Step 3 and a non-zero exit. No test runs.

(Corrected during execution: with `RAILS_ENV=development bin/rails test` there is nothing to refuse, because Rails 8.1's runner overwrites the variable with `test`. The guard covers `-e development` and test files run directly with `ruby -Itest`.)

- [ ] **Step 9: Commit**

```bash
git add app/models/catalog.rb test/models/catalog_test.rb test/test_helper.rb
git commit -m "Add the lists (Catalog) and a test-environment guard"
```

---

### Task 2: Characters and pieces

**Files:**
- Create: `db/migrate/<timestamp>_create_characters_and_pieces.rb`, `app/models/character.rb`, `app/models/piece.rb`
- Modify: `test/test_helper.rb`, `config/locales/en.yml`
- Test: `test/models/character_test.rb`, `test/models/piece_test.rb`

**Interfaces:**
- Consumes: `Catalog` (Task 1).
- Produces:

```ruby
# characters: name:string! (unique), position:integer!, power_k:integer! default 0,
#   dungeons_done:string[]! default [], tier:string! default "falta", infinito_3:boolean! default false,
#   frag_infinito:integer (null), cristais_missoes:boolean! default false, titles:string[]! default [], timestamps
# pieces: character:references! (foreign key), kind:string!, owned:boolean! default false,
#   props:string[]! default [], timestamps; unique index on [character_id, kind]

class Character < ApplicationRecord
  has_many :pieces, dependent: :destroy
  scope :ordered, -> { order(:position) }
  def create_missing_pieces!     # one Piece per Catalog piece key the character lacks; runs after_create
  def dungeon_done?(key)         # -> Boolean
  def title?(key)                # -> Boolean
  def toggle_dungeon!(key)       # -> true if now done; ArgumentError unless Catalog.dungeon(key)
  def toggle_title!(key)         # -> true if now held; ArgumentError unless key in Catalog.title_keys
  def power_label                # -> "750K"
  def previous_character         # -> Character or nil, by position
  def next_character             # -> Character or nil
end

class Piece < ApplicationRecord
  belongs_to :character
  def label                      # -> Catalog label, e.g. "Máscara"
  def applicable_props           # -> Array<Catalog::Entry>
  def prop?(key)                 # -> Boolean
  def toggle_owned!              # -> true if now owned
  def toggle_prop!(key)          # -> true if now ticked; ArgumentError unless the prop applies to this piece
  def props_count                # -> Integer, counts only props that apply to this piece
  def props_total                # -> Integer
  def complete?                  # -> props_count == props_total
end

# test/test_helper.rb, inside ActiveSupport::TestCase
def create_character(name: "EREB", position: 1, **attributes)  # -> Character.create!
def own(character, kinds)                                       # marks those pieces owned, resets the association
def set_props(character, kind, props)                           # sets one piece's props, resets the association
```

Validation rules: `name` present and unique; `position` an integer; `power_k` a whole number from 0 to 99_999; `frag_infinito` nil or a whole number from 0 to 999_999; `tier` in `Catalog.tier_keys`; `Piece#kind` in `Catalog.piece_keys` and unique per character. In `config/locales/en.yml` name the attributes for messages: `power_k` => "Power", `frag_infinito` => "Frag Infinito", `tier` => "Lendário/Caos".

- [ ] **Step 1: Write the failing tests**

`test/models/character_test.rb`:

```ruby
require "test_helper"

class CharacterTest < ActiveSupport::TestCase
  test "a new character gets one piece per catalog piece, none owned" do
    character = create_character
    assert_equal Catalog.piece_keys.sort, character.pieces.pluck(:kind).sort
    assert character.pieces.none?(&:owned)
  end

  test "defaults" do
    character = create_character
    assert_equal [ 0, [], "falta", false, nil, false, [] ],
      [ character.power_k, character.dungeons_done, character.tier, character.infinito_3,
        character.frag_infinito, character.cristais_missoes, character.titles ]
  end

  test "name is required and unique" do
    create_character(name: "EREB")
    assert_not Character.new(name: "EREB", position: 2).valid?
    assert_not Character.new(name: "", position: 2).valid?
  end

  test "power is a whole number from 0 to 99999" do
    character = create_character
    [ "-1", "12.5", "abc", "", "100000", "99999999999" ].each do |bad|
      character.power_k = bad
      assert_not character.valid?, bad.inspect
    end
    %w[ 0 750 99999 ].each do |good|
      character.power_k = good
      assert character.valid?, good.inspect
    end
  end

  test "frag infinito is empty or a whole number from 0" do
    character = create_character
    [ nil, "", "0", "7" ].each { |good| character.frag_infinito = good; assert character.valid?, good.inspect }
    [ "-1", "1.5", "abc" ].each { |bad| character.frag_infinito = bad; assert_not character.valid?, bad.inspect }
  end

  test "tier must be in the lists" do
    character = create_character
    character.tier = "mitico"
    assert_not character.valid?
  end

  test "toggle_dungeon! flips a dungeon and says whether it is now done" do
    character = create_character
    assert_equal true, character.toggle_dungeon!("tod")
    assert character.reload.dungeon_done?("tod")
    assert_equal false, character.toggle_dungeon!("tod")
    assert_not character.reload.dungeon_done?("tod")
  end

  test "toggle_dungeon! refuses a dungeon that is not in the lists" do
    character = create_character
    assert_raises(ArgumentError) { character.toggle_dungeon!("void_9") }
    assert_equal [], character.reload.dungeons_done
  end

  test "two dungeon ticks from stale copies both land" do
    character = create_character
    first = Character.find(character.id)
    second = Character.find(character.id)
    first.toggle_dungeon!("tod")
    second.toggle_dungeon!("calnat")
    assert_equal %w[ calnat tod ], character.reload.dungeons_done.sort
  end

  test "toggle_title! flips, refuses unknown titles, and survives stale copies" do
    character = create_character
    assert_equal true, character.toggle_title!("renak")
    assert character.reload.title?("renak")
    assert_raises(ArgumentError) { character.toggle_title!("campeao") }
    stale = Character.find(character.id)
    character.toggle_title!("vazio_1")
    stale.toggle_title!("harkyon")
    assert_equal %w[ harkyon renak vazio_1 ], character.reload.titles.sort
  end

  test "power_label" do
    assert_equal "1200K", create_character(power_k: 1200).power_label
  end

  test "previous_character and next_character follow position" do
    ereb = create_character(name: "EREB", position: 1)
    uno = create_character(name: "UNO", position: 2)
    iris = create_character(name: "IRIS", position: 3)
    assert_nil ereb.previous_character
    assert_equal uno, ereb.next_character
    assert_equal ereb, uno.previous_character
    assert_equal iris, uno.next_character
    assert_nil iris.next_character
  end
end
```

`test/models/piece_test.rb`:

```ruby
require "test_helper"

class PieceTest < ActiveSupport::TestCase
  setup do
    @character = create_character
    @elmo = @character.pieces.find_by!(kind: "elmo")
    @anel = @character.pieces.find_by!(kind: "anel")
  end

  test "kind must be a catalog piece, once per character" do
    assert_not @character.pieces.build(kind: "cinto").valid?
    assert_not @character.pieces.build(kind: "elmo").valid?
  end

  test "label" do
    assert_equal "Máscara", @character.pieces.find_by!(kind: "mascara").label
  end

  test "toggle_owned! flips" do
    assert_equal true, @elmo.toggle_owned!
    assert @elmo.reload.owned
    assert_equal false, @elmo.toggle_owned!
  end

  test "toggle_prop! flips a prop that applies" do
    assert_equal true, @elmo.toggle_prop!("back_attack")
    assert @elmo.reload.prop?("back_attack")
    assert_equal false, @elmo.toggle_prop!("back_attack")
    assert_not @elmo.reload.prop?("back_attack")
  end

  test "toggle_prop! refuses back attack on anel and props that are not in the lists" do
    assert_raises(ArgumentError) { @anel.toggle_prop!("back_attack") }
    assert_raises(ArgumentError) { @elmo.toggle_prop!("lifesteal") }
    assert_equal [ [], [] ], [ @anel.reload.props, @elmo.reload.props ]
  end

  test "two prop ticks from stale copies both land" do
    first = Piece.find(@elmo.id)
    second = Piece.find(@elmo.id)
    first.toggle_prop!("ataque")
    second.toggle_prop!("dano_critico")
    assert_equal %w[ ataque dano_critico ], @elmo.reload.props.sort
  end

  test "props_count ignores props that do not apply or are not in the lists" do
    @anel.update_columns(props: %w[ ataque back_attack lifesteal ])
    assert_equal 1, @anel.props_count
    assert_equal 4, @anel.props_total
    assert_equal 5, @elmo.props_total
  end

  test "complete? when every prop that applies is ticked" do
    @anel.update!(props: %w[ acerto_critico dano_critico ataque ataque_especial ])
    @elmo.update!(props: %w[ acerto_critico dano_critico ataque ataque_especial ])
    assert @anel.complete?
    assert_not @elmo.complete?
  end
end
```

- [ ] **Step 2: Add the test helpers and the wipe** to `test/test_helper.rb`

After `require "rails/test_help"`:

```ruby
# The CI seed check (`db:seed:replant` in test) and `db:prepare` inside the dev container leave the 25 seeded
# characters in the test database. Every run starts from an empty one. Safe: the guard above already ran.
Piece.delete_all
Character.delete_all
```

Inside `ActiveSupport::TestCase`, add `create_character`, `own` and `set_props` with the signatures above.

- [ ] **Step 3: Run and see them fail**

Run: `bin/rails test test/models`
Expected: errors, `uninitialized constant Piece` / `Character`.

- [ ] **Step 4: Write the migration** with the columns in the Interfaces block. Unique indexes on `characters.name` and on `pieces [character_id, kind]`. Then run `bin/rails db:migrate`. Expected: `db/schema.rb` is created with both tables.

- [ ] **Step 5: Implement `Character` and `Piece`**

The toggles must re-read the row under a lock before changing a list, or the stale-copy tests fail: wrap the read-modify-write in `with_lock`. Everything else follows from the signatures and tests.

- [ ] **Step 6: Run and see them pass**

Run: `bin/rails test test/models`
Expected: 0 failures, 0 errors.

- [ ] **Step 7: Commit**

```bash
git add db app/models config/locales test
git commit -m "Add characters and pieces with validated, lock-safe ticks"
```

---

### Task 3: Counts and the account summary

**Files:**
- Create: `app/models/account_summary.rb`
- Modify: `app/models/character.rb`
- Test: `test/models/character_counts_test.rb`, `test/models/account_summary_test.rb`

**Interfaces:**
- Consumes: `Catalog`, `Character`, `Piece`, test helpers (Tasks 1 and 2).
- Produces:

```ruby
class Character
  def dungeons_left(period = nil)  # -> Integer; catalog dungeons of that period (all when nil) not done
  def ordered_pieces               # -> Array<Piece> in Catalog order; pieces whose kind left the lists are skipped
  def gear_count                   # -> Integer, owned among ordered_pieces
  def gear_total                   # -> Integer, Catalog::PIECES.size
  def missing_pieces               # -> Array<Piece>, not owned, Catalog order
  def props_count                  # -> Integer, sum of Piece#props_count over ordered_pieces
  def props_total                  # -> Catalog.props_per_character
  def complete_pieces_count        # -> Integer
end

class AccountSummary
  def initialize(characters)       # an Enumerable of Character; callers preload with includes(:pieces)
  attr_reader :daily_left, :daily_total, :weekly_left, :weekly_total,
              :props_count, :props_total, :complete_pieces, :pieces_total
end
```

All counts work in memory on the loaded `pieces` association. No per-call queries.

- [ ] **Step 1: Write the failing tests**

`test/models/character_counts_test.rb`:

```ruby
require "test_helper"

class CharacterCountsTest < ActiveSupport::TestCase
  setup do
    @character = create_character(dungeons_done: %w[ calnat ilusoes ])
    own(@character, %w[ elmo arma anel ])
    set_props(@character, "elmo", %w[ acerto_critico dano_critico ataque ataque_especial back_attack ])
    set_props(@character, "anel", %w[ acerto_critico dano_critico ])
  end

  test "dungeons left by period" do
    assert_equal [ 1, 2, 3 ],
      [ @character.dungeons_left(:daily), @character.dungeons_left(:weekly), @character.dungeons_left ]
  end

  test "a stored dungeon that is no longer in the lists changes nothing" do
    @character.update_columns(dungeons_done: %w[ calnat old_raid ])
    assert_equal [ 1, 3 ], [ @character.dungeons_left(:daily), @character.dungeons_left(:weekly) ]
  end

  test "gear" do
    assert_equal [ 3, 15 ], [ @character.gear_count, @character.gear_total ]
    assert_equal %w[ Cota Calça Luva Bota Capa Diadema Máscara Asas Facas Escudo Brinco Piercing ],
      @character.missing_pieces.map(&:label)
  end

  test "props" do
    assert_equal [ 7, 72, 1 ],
      [ @character.props_count, @character.props_total, @character.complete_pieces_count ]
  end

  test "a piece whose kind left the lists is skipped everywhere" do
    Piece.where(character: @character, kind: "elmo").update_all(kind: "cinto")
    @character.reload
    assert_equal Catalog.piece_keys - [ "elmo" ], @character.ordered_pieces.map(&:kind)
    assert_equal [ 2, 2, 0 ], [ @character.gear_count, @character.props_count, @character.complete_pieces_count ]
  end
end
```

`test/models/account_summary_test.rb`:

```ruby
require "test_helper"

class AccountSummaryTest < ActiveSupport::TestCase
  test "totals over all characters" do
    ereb = create_character(name: "EREB", position: 1, dungeons_done: %w[ calnat ilusoes void_123 void_4 ])
    uno = create_character(name: "UNO", position: 2)
    set_props(ereb, "anel", %w[ acerto_critico dano_critico ataque ataque_especial ])
    set_props(uno, "elmo", %w[ ataque ])

    summary = AccountSummary.new(Character.ordered.includes(:pieces))

    assert_equal [ 3, 4 ], [ summary.daily_left, summary.daily_total ]
    assert_equal [ 3, 6 ], [ summary.weekly_left, summary.weekly_total ]
    assert_equal [ 5, 144 ], [ summary.props_count, summary.props_total ]
    assert_equal [ 1, 30 ], [ summary.complete_pieces, summary.pieces_total ]
  end

  test "no characters gives zeros" do
    summary = AccountSummary.new(Character.none)
    assert_equal [ 0, 0, 0, 0, 0, 0, 0, 0 ],
      [ summary.daily_left, summary.daily_total, summary.weekly_left, summary.weekly_total,
        summary.props_count, summary.props_total, summary.complete_pieces, summary.pieces_total ]
  end
end
```

- [ ] **Step 2: Run and see them fail**

Run: `bin/rails test test/models/character_counts_test.rb test/models/account_summary_test.rb`
Expected: `NoMethodError: undefined method 'dungeons_left'` and `uninitialized constant AccountSummary`.

- [ ] **Step 3: Implement the count methods on `Character` and the `AccountSummary` class.**

- [ ] **Step 4: Run and see them pass**

Run: `bin/rails test test/models`
Expected: 0 failures, 0 errors.

- [ ] **Step 5: Commit**

```bash
git add app/models test/models
git commit -m "Add per-character counts and the account summary"
```

---

### Task 4: Starting data from the sheet

**Files:**
- Create: `db/seeds/characters.yml`
- Modify: `db/seeds.rb`
- Test: `test/models/seeds_test.rb`

**Interfaces:**
- Consumes: `Character`, `Piece`, `Catalog`, `AccountSummary`.
- Produces: `db/seeds/characters.yml`, a YAML list in sheet order. One entry per character:

```yaml
- name: EREB
  power_k: 750
  dungeons_done: [calnat, ilusoes, void_123, void_4]
  tier: caos
  infinito_3: true
  cristais_missoes: true
  titles: [vazio_1]
  owned: [elmo, cota, calca, luva, bota, capa, arma, diadema, facas, escudo, anel, brinco, piercing]
  props:                # only for UNO, EREB, IRIS, KALLIA, MARI, VEIGAS; omitted for the rest
    elmo: [acerto_critico, dano_critico, ataque, ataque_especial, back_attack]
    cota: [acerto_critico, dano_critico, ataque, back_attack]
```

`position` is the entry's place in the file, starting at 1. `frag_infinito` is not in the file (it starts empty).

- [ ] **Step 1: Write the failing test** in `test/models/seeds_test.rb`

```ruby
require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  NAMES = %w[ EREB UNO IRIS KALLIA MARI VEIGAS AI DECANE ELESIS LIRE ARME SIEGHART JIN LASS DIO ZERO LUPUS
              HOLY REY AMY RONAN RYAN AZIN LIN EDEL ].freeze

  setup { Rails.application.load_seed }

  def find(name) = Character.includes(:pieces).find_by!(name: name)

  test "imports the 25 characters in sheet order, each with 15 pieces" do
    assert_equal NAMES, Character.ordered.pluck(:name)
    assert_equal 375, Piece.count
  end

  test "power" do
    assert_equal [ 750, 1200, 1250, 150, 450 ], %w[ EREB UNO MARI KALLIA EDEL ].map { |name| find(name).power_k }
  end

  test "dungeons" do
    assert_equal %w[ calnat ilusoes void_123 void_4 ], find("EREB").dungeons_done.sort
    assert_equal %w[ calnat void_123 ], find("MARI").dungeons_done.sort
    assert_equal %w[ calnat ], find("HOLY").dungeons_done
    assert_equal [], find("IRIS").dungeons_done
  end

  test "account totals match the sheet" do
    summary = AccountSummary.new(Character.ordered.includes(:pieces))
    assert_equal [ 44, 50 ], [ summary.daily_left, summary.daily_total ]
    assert_equal [ 65, 75 ], [ summary.weekly_left, summary.weekly_total ]
    assert_equal [ 242, 1800 ], [ summary.props_count, summary.props_total ]
    assert_equal [ 29, 375 ], [ summary.complete_pieces, summary.pieces_total ]
  end

  test "props are imported for six characters only" do
    assert_equal [ 45, 66, 39, 31, 28, 33 ],
      %w[ UNO EREB IRIS KALLIA MARI VEIGAS ].map { |name| find(name).props_count }
    assert_equal [ 0, 0, 0 ], %w[ AI DIO SIEGHART ].map { |name| find(name).props_count }
  end

  test "gear" do
    assert_equal 13, find("EREB").gear_count
    assert_equal %w[ Máscara Asas ], find("EREB").missing_pieces.map(&:label)
    assert_equal [ 15, 3, 2 ], %w[ UNO SIEGHART RYAN ].map { |name| find(name).gear_count }
  end

  test "kept trackers" do
    assert_equal %w[ caos caos falta falta ], %w[ EREB MARI HOLY IRIS ].map { |name| find(name).tier }
    assert_equal [ true, true, false ], %w[ EREB HOLY IRIS ].map { |name| find(name).infinito_3 }
    assert_equal %w[ renak vazio_1 ], find("UNO").titles.sort
    assert_equal %w[ vazio_1 ], find("EREB").titles
    assert Character.all.all?(&:cristais_missoes)
    assert Character.all.all? { |character| character.frag_infinito.nil? }
  end

  test "seeding again changes nothing and never overwrites progress" do
    ereb = find("EREB")
    ereb.update!(power_k: 999)
    ereb.toggle_dungeon!("tod")
    ereb.pieces.find_by!(kind: "mascara").toggle_owned!

    Rails.application.load_seed

    assert_equal [ 25, 375 ], [ Character.count, Piece.count ]
    ereb = find("EREB")
    assert_equal 999, ereb.power_k
    assert ereb.dungeon_done?("tod")
    assert ereb.pieces.find_by!(kind: "mascara").owned
  end

  test "a character missing from the database is added without touching the others" do
    find("EDEL").destroy
    find("EREB").update!(power_k: 999)
    Rails.application.load_seed
    assert_equal [ 25, 999, 25 ], [ Character.count, find("EREB").power_k, find("EDEL").position ]
  end
end
```

- [ ] **Step 2: Run and see it fail**

Run: `bin/rails test test/models/seeds_test.rb`
Expected: FAIL, no characters.

- [ ] **Step 3: Generate `db/seeds/characters.yml` from the spec's appendix**

Do not hand-type it. Write a throwaway script (outside the repo, not committed) that parses tables A1 to A4 of the spec and writes the YAML. The table headers equal the `Catalog` labels, so map header to key through `Catalog`. Rules:

- A1: `Power (K)` is `power_k`; each dungeon column with `Y` goes into `dungeons_done`.
- A2: `Lendário/Caos (raw)` `CAOS` => `caos`, `FALTA` => `falta`; `Infinito 3+` => `infinito_3`; `Missões` => `cristais_missoes`; title columns with `Y` go into `titles`; ignore `Frag Infinito (raw)`.
- A3: piece columns with `Y` go into `owned`.
- A4: for each row, the prop columns with `Y` go into `props[piece]` (`n/a` and `-` are skipped). Only the six characters in A4 get a `props` key.

- [ ] **Step 4: Implement `db/seeds.rb`**

For each entry in file order: skip it if a character with that name exists; otherwise, in one transaction, create the character with its attributes and position, then set `owned` and `props` on its pieces. Nothing else.

- [ ] **Step 5: Run and see it pass**

Run: `bin/rails test test/models/seeds_test.rb`
Expected: 9 runs, 0 failures. The totals (44, 65, 242, 29 and the six prop counts) are the check that the YAML matches the sheet. If one is off, fix the conversion, not the test.

- [ ] **Step 6: Seed the development database**

Run: `bin/rails db:seed && bin/rails runner 'puts Character.count, Piece.count'`
Expected: `25` and `375`.

- [ ] **Step 7: Commit**

```bash
git add db/seeds.rb db/seeds test/models/seeds_test.rb
git commit -m "Seed the 25 characters from the sheet, never overwriting progress"
```

---

### Task 5: The board

**Files:**
- Create: `app/controllers/characters_controller.rb`, `app/views/characters/index.html.erb`, `_summary.html.erb`, `_card.html.erb`, `_dungeons.html.erb`, `toggle_dungeon.turbo_stream.erb`, `app/assets/stylesheets/board.css`
- Modify: `config/routes.rb`, `app/views/layouts/application.html.erb`, `app/assets/stylesheets/application.css`
- Test: `test/controllers/board_test.rb`

**Interfaces:**
- Consumes: `Character.ordered`, counts, `AccountSummary`, `Catalog`.
- Produces:
  - Routes: `root`, and `toggle_dungeon_character_path(character, key:)` (POST).
  - `CharactersController#index`, `#toggle_dungeon`.
  - Partials, each rendering its own root element with the id from the DOM contract:
    - `characters/_summary` (local `summary`), root `<section id="summary">`. Stat texts: `Daily left 44/50`, `Weekly left 65/75`, `Props 242/1800`, `Pieces at 100% 29/375`, each in its `[data-stat]` element.
    - `characters/_card` (local `character`), root `<article id=dom_id(character, :card) data-board-target="card" data-name=name.downcase data-left=character.dungeons_left>`. Name in an `<h2>`.
    - `characters/_dungeons` (locals `character`, optional `id`), root `<div id=id>`. One `[data-period]` group per `Catalog::PERIODS` entry, headed `Today · N left` / `This week · N left`, with one `button_to` chip per dungeon: text is the dungeon label, `aria-pressed` is whether it is done, target is `toggle_dungeon_character_path`.
  - Card text: power as `power_label`; `Gear 13/15` followed by `missing: Máscara, Asas` or `complete`; `Props 66/72` with a `<progress>`.

`toggle_dungeon`: unknown key => `head :not_found`. Otherwise toggle and respond to `turbo_stream` with replaces for the card and `#summary` (the summary needs all characters reloaded), and to `html` with a redirect to `root_path`.

Layout: `<title>` "GC Grind"; when `notice` is set render `<p id="flash" role="status">`; wrap `yield` in `<main>`.

- [ ] **Step 1: Write the failing test** in `test/controllers/board_test.rb`

```ruby
require "test_helper"

class BoardTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @ereb = create_character(name: "EREB", position: 2, power_k: 750,
                             dungeons_done: %w[ calnat ilusoes void_123 void_4 ])
    @uno = create_character(name: "UNO", position: 1, power_k: 1200)
    own(@ereb, Catalog.piece_keys - %w[ mascara asas ])
  end

  test "lists every character in position order" do
    get root_path
    assert_response :success
    assert_equal %w[ UNO EREB ], css_select("[data-board-target=card] h2").map { |heading| heading.text.strip }
  end

  test "a card shows power, dungeons left, missing gear and props" do
    get root_path
    assert_select "##{dom_id(@ereb, :card)}[data-name=ereb][data-left='1']" do
      assert_select "*", text: /750K/
      assert_select "[data-period=daily]", text: /Today · 1 left/
      assert_select "[data-period=weekly]", text: /This week · 0 left/
      assert_select "[data-period=daily] button[aria-pressed=true]", text: "Calnat"
      assert_select "[data-period=daily] button[aria-pressed=false]", text: "TOD"
      assert_select "[data-period=weekly] button[aria-pressed=true]", 3
      assert_select "*", text: /Gear\s+13\/15/
      assert_select "*", text: /missing: Máscara, Asas/
      assert_select "*", text: /Props\s+0\/72/
    end
  end

  test "the summary adds everyone up" do
    get root_path
    assert_select "#summary [data-stat=daily]", text: /Daily left\s+3\/4/
    assert_select "#summary [data-stat=weekly]", text: /Weekly left\s+3\/6/
    assert_select "#summary [data-stat=props]", text: /Props\s+0\/144/
    assert_select "#summary [data-stat=pieces]", text: /Pieces at 100%\s+0\/30/
  end

  test "ticking a dungeon saves it and re-renders the card and the summary" do
    post toggle_dungeon_character_path(@ereb, key: "tod"), as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert @ereb.reload.dungeon_done?("tod")
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :card)
    assert_select "turbo-stream[action=replace][target=summary]"
  end

  test "ticking again unticks" do
    2.times { post toggle_dungeon_character_path(@ereb, key: "tod"), as: :turbo_stream }
    assert_not @ereb.reload.dungeon_done?("tod")
  end

  test "a dungeon that is not in the lists is refused and stores nothing" do
    post toggle_dungeon_character_path(@ereb, key: "void_9"), as: :turbo_stream
    assert_response :not_found
    assert_equal %w[ calnat ilusoes void_123 void_4 ], @ereb.reload.dungeons_done.sort
  end

  test "without Turbo the tick still saves and returns to the board" do
    post toggle_dungeon_character_path(@ereb, key: "tod")
    assert_redirected_to root_path
    assert @ereb.reload.dungeon_done?("tod")
  end
end
```

- [ ] **Step 2: Run and see it fail**

Run: `bin/rails test test/controllers/board_test.rb`
Expected: errors, `undefined local variable or method 'root_path'`.

- [ ] **Step 3: Add the routes, controller, views and stream template** as described in Interfaces. Load characters with `Character.ordered.includes(:pieces)`.

- [ ] **Step 4: Run and see it pass**

Run: `bin/rails test test/controllers/board_test.rb`
Expected: 7 runs, 0 failures.

- [ ] **Step 5: Style it**

`application.css`: the tokens from Global Constraints, base type, the chip (a button: outlined when `aria-pressed="false"`, filled with a check mark from `::before` when `"true"`), plain buttons, flash. `board.css`: top bar, summary strip, card grid, card. The two dungeon groups must read as two groups. Missing gear uses the `missing` colour.

- [ ] **Step 6: Look at it**

Run `bin/dev`, open `http://localhost:3000`. Expected: 25 cards in sheet order; EREB shows `750K`, `Today · 1 left`, `Gear 13/15`, `missing: Máscara, Asas`, `Props 66/72`; summary reads `Daily left 44/50`, `Weekly left 65/75`, `Props 242/1800`, `Pieces at 100% 29/375`. Tick and untick one dungeon and watch the counts move, then leave the data as it was. Stop the server.

- [ ] **Step 7: Commit**

```bash
git add app config test
git commit -m "Add the board: cards, account summary, dungeon ticks"
```

---

### Task 6: Search, filter and the save-failure banner

**Files:**
- Create: `app/javascript/controllers/board_controller.js`, `app/javascript/controllers/save_status_controller.js`, `test/application_system_test_case.rb`, `test/system/board_test.rb`
- Modify: `app/views/characters/index.html.erb`, `app/views/layouts/application.html.erb`, `app/assets/stylesheets/board.css`
- Delete: `app/javascript/controllers/hello_controller.js`

**Interfaces:**
- Consumes: the card attributes `data-board-target="card"`, `data-name`, `data-left` (Task 5).
- Produces:
  - Board controls inside the element carrying `data-controller="board"`: a search `<input type="search" placeholder="Search character">`, a checkbox labelled `With dungeons left`, and a message `No characters match` that is hidden unless no card is visible.
  - `board` controller: a card is visible when its `data-name` contains the trimmed, lower-cased query and (filter off or `data-left` > 0). Hide with the `hidden` attribute. Re-apply on the search box's `input`, `change` and `search` events (WebDriver's clear fires only `change`; the browser's own clear button fires `search`), on the checkbox's `change`, and whenever a card target connects, so a card replaced by a Turbo Stream obeys the current search. `Esc` in the search box clears it.
  - `save-status` controller on `<body>`: on `turbo:fetch-request-error` show `#save-error` (hidden by default, `role="alert"`, text `Could not save. The app is not responding, so your last change was not kept.`); hide it again on the next successful `turbo:submit-end`.
  - `ApplicationSystemTestCase`: `driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1000 ]`, includes `ActionView::RecordIdentifier`, and this helper:

```ruby
# Runs the block, then waits until the element matching css has been replaced by a Turbo Stream.
def wait_for_rerender(css)
  page.execute_script("document.querySelector(arguments[0]).dataset.stale = '1'", css)
  yield
  assert_no_selector "#{css}[data-stale]"
end
```

- [ ] **Step 1: Write the failing system test** in `test/system/board_test.rb`

```ruby
require "application_system_test_case"

class BoardSystemTest < ApplicationSystemTestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, dungeons_done: %w[ calnat ])
    @uno = create_character(name: "UNO", position: 2, dungeons_done: Catalog.dungeon_keys)
    @mari = create_character(name: "MARI", position: 3)
    visit root_path
  end

  test "typing part of a name narrows the cards, ignoring case and stray spaces" do
    fill_in "Search character", with: "  eRe "
    assert_selector "[data-board-target=card]", count: 1
    assert_selector "[data-board-target=card]", text: "EREB"
  end

  test "no match says so, and clearing brings every card back" do
    fill_in "Search character", with: "zzz"
    assert_no_selector "[data-board-target=card]"
    assert_text "No characters match"
    fill_in "Search character", with: ""
    assert_selector "[data-board-target=card]", count: 3
    assert_no_text "No characters match"
  end

  test "Esc clears the search" do
    fill_in "Search character", with: "mari"
    assert_selector "[data-board-target=card]", count: 1
    find_field("Search character").send_keys(:escape)
    assert_selector "[data-board-target=card]", count: 3
    assert_field "Search character", with: ""
  end

  test "With dungeons left hides characters that are done, and combines with the search" do
    check "With dungeons left"
    assert_selector "[data-board-target=card]", count: 2
    assert_no_selector "[data-board-target=card]", text: "UNO"
    fill_in "Search character", with: "un"
    assert_no_selector "[data-board-target=card]"
  end

  test "ticking a dungeon keeps the search in place" do
    fill_in "Search character", with: "ere"
    within("##{dom_id(@ereb, :card)}") { click_button "TOD" }
    assert_selector "##{dom_id(@ereb, :card)} button[aria-pressed=true]", text: "TOD"
    assert_selector "##{dom_id(@ereb, :card)} [data-period=daily]", text: "0 left"
    assert_field "Search character", with: "ere"
    assert_selector "[data-board-target=card]", count: 1
    assert @ereb.reload.dungeon_done?("tod")
  end

  test "a failed request shows the save-failure banner" do
    assert_no_selector "#save-error"
    page.execute_script("document.dispatchEvent(new CustomEvent('turbo:fetch-request-error', { bubbles: true }))")
    assert_selector "#save-error", text: "Could not save"
  end
end
```

- [ ] **Step 2: Create `test/application_system_test_case.rb`** as described in Interfaces.

- [ ] **Step 3: Run and see it fail**

Run: `bin/rails test:system`
Expected: failures, no field "Search character".

- [ ] **Step 4: Add the controls to the board, the banner to the layout, and write the two Stimulus controllers.** Delete `hello_controller.js`.

- [ ] **Step 5: Run and see it pass**

Run: `bin/rails test:system`
Expected: 6 runs, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add -A app test
git commit -m "Add board search, dungeons-left filter and a save-failure banner"
```

---

### Task 7: The three resets

**Files:**
- Create: `app/models/dungeon_reset.rb`, `app/controllers/resets_controller.rb`, `app/helpers/resets_helper.rb`, `app/views/characters/_resets.html.erb`
- Modify: `config/routes.rb`, `app/views/characters/index.html.erb`, `app/assets/stylesheets/board.css`
- Test: `test/models/dungeon_reset_test.rb`, `test/controllers/resets_controller_test.rb`, `test/system/resets_test.rb`

**Interfaces:**
- Consumes: `Catalog.dungeon_keys(period)`, `Character`.
- Produces:

```ruby
class DungeonReset
  SCOPES = %w[ daily weekly all ].freeze
  def self.run!(scope)  # -> Integer, number of characters. ArgumentError unless SCOPES.include?(scope.to_s).
end

module ResetsHelper
  def reset_confirmation(scope, count)  # -> String
  def reset_notice(scope, count)        # -> String
end
```

`run!`: `daily` and `weekly` remove that period's catalog keys from every character's `dungeons_done`; `all` empties the list. One transaction. It writes only the `dungeons_done` column (`update_columns` / `update_all`), so nothing else, not even `updated_at`, changes.

Route: `resets_path(scope:)` (POST). `ResetsController#create`: scope not in `SCOPES` => `head :unprocessable_entity`; otherwise run and `redirect_to root_path, notice: reset_notice(...), status: :see_other`.

Copy, with the dungeon labels joined by `", "` from `Catalog` and N from `Character.count`:

| scope | Button | Confirmation | Notice |
|---|---|---|---|
| `daily` | Reset daily | `Reset the daily dungeons (TOD, Calnat) for all N characters? Weekly dungeons, power, gear and props are not affected.` | `Daily dungeons reset for all N characters.` |
| `weekly` | Reset weekly | `Reset the weekly dungeons (Ilusões, Void 1/2/3, Void 4) for all N characters? Daily dungeons, power, gear and props are not affected.` | `Weekly dungeons reset for all N characters.` |
| `all` | Reset all | `Reset all daily and weekly dungeons for all N characters? Power, gear and props are not affected.` | `All dungeons reset for all N characters.` |

`_resets` renders three `button_to` forms in that order; the confirmation goes on the form as `data-turbo-confirm`. Reset all is styled as the dangerous one and sits last, apart from the other two.

- [ ] **Step 1: Write the failing tests**

`test/models/dungeon_reset_test.rb`:

```ruby
require "test_helper"

class DungeonResetTest < ActiveSupport::TestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, tier: "caos", infinito_3: true,
                             frag_infinito: 12, cristais_missoes: true, titles: %w[ vazio_1 ],
                             dungeons_done: Catalog.dungeon_keys)
    @uno = create_character(name: "UNO", position: 2, power_k: 1200, dungeons_done: %w[ tod void_4 ])
    own(@ereb, %w[ elmo anel ])
    set_props(@ereb, "elmo", %w[ ataque back_attack ])
  end

  def kept_state
    [ Character.order(:id).map { |character| character.attributes.except("dungeons_done") },
      Piece.order(:id).map(&:attributes) ]
  end

  test "daily clears TOD and Calnat for everyone and nothing else" do
    before = kept_state
    assert_equal 2, DungeonReset.run!("daily")
    assert_equal %w[ ilusoes void_123 void_4 ], @ereb.reload.dungeons_done.sort
    assert_equal %w[ void_4 ], @uno.reload.dungeons_done
    assert_equal before, kept_state
  end

  test "weekly clears Ilusões and the Voids for everyone and nothing else" do
    before = kept_state
    assert_equal 2, DungeonReset.run!("weekly")
    assert_equal %w[ calnat tod ], @ereb.reload.dungeons_done.sort
    assert_equal %w[ tod ], @uno.reload.dungeons_done
    assert_equal before, kept_state
  end

  test "all clears every dungeon and nothing else" do
    before = kept_state
    assert_equal 2, DungeonReset.run!(:all)
    assert_equal [ [], [] ], [ @ereb.reload.dungeons_done, @uno.reload.dungeons_done ]
    assert_equal before, kept_state
  end

  test "an unknown scope raises and changes nothing" do
    [ "monthly", "", nil ].each do |scope|
      assert_raises(ArgumentError) { DungeonReset.run!(scope) }
    end
    assert_equal Catalog.dungeon_keys.sort, @ereb.reload.dungeons_done.sort
  end

  test "daily leaves a stored key it does not know alone" do
    @uno.update_columns(dungeons_done: %w[ tod old_raid ])
    DungeonReset.run!("daily")
    assert_equal %w[ old_raid ], @uno.reload.dungeons_done
  end
end
```

`test/controllers/resets_controller_test.rb`:

```ruby
require "test_helper"

class ResetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, dungeons_done: Catalog.dungeon_keys)
    @uno = create_character(name: "UNO", position: 2)
  end

  test "each scope resets its dungeons and returns to the board saying so" do
    { "daily" => [ "Daily dungeons reset for all 2 characters.", %w[ ilusoes void_123 void_4 ] ],
      "weekly" => [ "Weekly dungeons reset for all 2 characters.", %w[ calnat tod ] ],
      "all" => [ "All dungeons reset for all 2 characters.", [] ] }.each do |scope, (notice, left_done)|
      @ereb.update!(dungeons_done: Catalog.dungeon_keys)
      post resets_path(scope: scope)
      assert_redirected_to root_path
      follow_redirect!
      assert_select "#flash", text: notice
      assert_equal left_done, @ereb.reload.dungeons_done.sort
      assert_equal 750, @ereb.power_k
    end
  end

  test "an unknown or missing scope is refused and nothing changes" do
    post resets_path(scope: "everything")
    assert_response :unprocessable_entity
    post resets_path
    assert_response :unprocessable_entity
    assert_equal Catalog.dungeon_keys.sort, @ereb.reload.dungeons_done.sort
  end

  test "the board has the three buttons, each asking first and naming what it clears" do
    get root_path
    { "daily" => [ "Reset daily", "Reset the daily dungeons (TOD, Calnat) for all 2 characters? " \
                                   "Weekly dungeons, power, gear and props are not affected." ],
      "weekly" => [ "Reset weekly", "Reset the weekly dungeons (Ilusões, Void 1/2/3, Void 4) for all 2 characters? " \
                                     "Daily dungeons, power, gear and props are not affected." ],
      "all" => [ "Reset all", "Reset all daily and weekly dungeons for all 2 characters? " \
                               "Power, gear and props are not affected." ] }.each do |scope, (label, question)|
      assert_select "form[action=?][data-turbo-confirm=?] button", resets_path(scope: scope), question, text: label
    end
  end
end
```

`test/system/resets_test.rb`:

```ruby
require "application_system_test_case"

class ResetsSystemTest < ApplicationSystemTestCase
  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, dungeons_done: Catalog.dungeon_keys)
    @uno = create_character(name: "UNO", position: 2)
    visit root_path
  end

  test "saying no to the question changes nothing" do
    dismiss_confirm { click_button "Reset all" }
    assert_selector "##{dom_id(@ereb, :card)} button[aria-pressed=true]", count: 5
    assert_equal 5, @ereb.reload.dungeons_done.size
  end

  test "Reset daily clears only the daily ticks, then Reset weekly clears the rest" do
    accept_confirm { click_button "Reset daily" }
    assert_text "Daily dungeons reset for all 2 characters."
    assert_selector "##{dom_id(@ereb, :card)} [data-period=daily] button[aria-pressed=true]", count: 0
    assert_selector "##{dom_id(@ereb, :card)} [data-period=weekly] button[aria-pressed=true]", count: 3

    accept_confirm { click_button "Reset weekly" }
    assert_text "Weekly dungeons reset for all 2 characters."
    assert_selector "##{dom_id(@ereb, :card)} button[aria-pressed=true]", count: 0
    assert_selector "##{dom_id(@ereb, :card)}", text: "750K"
  end
end
```

- [ ] **Step 2: Run and see them fail**

Run: `bin/rails test test/models/dungeon_reset_test.rb test/controllers/resets_controller_test.rb`
Expected: `uninitialized constant DungeonReset`, `undefined method 'resets_path'`.

- [ ] **Step 3: Implement `DungeonReset`, the route, `ResetsController`, `ResetsHelper` and `_resets`; render `_resets` in the board's top bar.**

- [ ] **Step 4: Run and see them pass**

Run: `bin/rails test test/models/dungeon_reset_test.rb test/controllers/resets_controller_test.rb && bin/rails test:system`
Expected: 0 failures, 0 errors.

- [ ] **Step 5: Commit**

```bash
git add app config test
git commit -m "Add Reset daily, Reset weekly and Reset all"
```

---

### Task 8: A character's page

**Files:**
- Create: `app/views/characters/show.html.erb`, `_details.html.erb`, `details.turbo_stream.erb`, `app/javascript/controllers/autosave_controller.js`, `app/assets/stylesheets/character.css`
- Modify: `app/controllers/characters_controller.rb`, `config/routes.rb`, `app/views/characters/_card.html.erb`, `app/views/characters/toggle_dungeon.turbo_stream.erb`
- Test: `test/controllers/character_page_test.rb`, `test/system/character_page_test.rb`

**Interfaces:**
- Consumes: `Character` (validation, `toggle_title!`, neighbours), `_dungeons` partial, `wait_for_rerender`.
- Produces:
  - Routes: `character_path(character)` (GET, PATCH), `toggle_title_character_path(character, key:)` (POST).
  - `#show`: `<h1>` with the name; links to `previous_character` and `next_character` when they exist (link text contains the neighbour's name); a `Board` link to `root_path`; then three regions: `_dungeons` with `id: dom_id(character, :dungeons)`, `_details`, and a placeholder for gear (Task 9).
  - `_details` (locals `character`, optional `errors`), root `<section id=dom_id(character, :details)>`:
    - Power: a `form_with model: character` holding a number field labelled `Power`, followed by `K`. The form has `novalidate`, `data-controller="autosave"`, and the field has `data-action="change->autosave#submit"`.
    - Frag Infinito: the same pattern, labelled `Frag Infinito`.
    - Lendário/Caos: three `button_to` PATCH buttons (Falta, Lendário, Caos) sending `character[tier]`, `aria-pressed` on the current one.
    - Infinito 3+ and Cristais `Missões`: one `button_to` PATCH button each, sending the opposite of the stored value, `aria-pressed` for the stored value.
    - Títulos: one `button_to` POST chip per title to `toggle_title_character_path`.
    - `errors`, when given, in a `<p role="alert">`.
  - `#update`: permits only `power_k`, `frag_infinito`, `tier`, `infinito_3`, `cristais_missoes`. Success => render the `details` stream (replace the details region). Failure => the same stream with status 422, the region rendered from the stored values with the error messages. `html` format: redirect to the character.
  - `#toggle_title`: unknown key => `head :not_found`; otherwise toggle and render the `details` stream.
  - `toggle_dungeon.turbo_stream.erb` gains a third replace: `dom_id(character, :dungeons)` with `_dungeons`.
  - `_card`: the name in the `<h2>` becomes a link to `character_path`.
  - `autosave` controller: `submit()` calls `this.element.requestSubmit()`.

- [ ] **Step 1: Write the failing tests**

`test/controllers/character_page_test.rb`:

```ruby
require "test_helper"

class CharacterPageTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @ereb = create_character(name: "EREB", position: 1, power_k: 750, tier: "caos", titles: %w[ vazio_1 ])
    @uno = create_character(name: "UNO", position: 2)
    @iris = create_character(name: "IRIS", position: 3)
  end

  def save(attributes) = patch(character_path(@ereb), params: { character: attributes }, as: :turbo_stream)

  test "the page shows the character, its neighbours and the way back" do
    get character_path(@uno)
    assert_response :success
    assert_select "h1", text: "UNO"
    assert_select "a[href=?]", character_path(@ereb), text: /EREB/
    assert_select "a[href=?]", character_path(@iris), text: /IRIS/
    assert_select "a[href=?]", root_path, text: "Board"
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
      assert_select "button[aria-pressed=true]", text: "Caos"
      assert_select "button[aria-pressed=false]", text: "Lendário"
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
      assert_response :unprocessable_entity, bad.inspect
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
    assert_response :unprocessable_entity
    assert_nil @ereb.reload.frag_infinito
  end

  test "tier, infinito 3+ and missões" do
    save(tier: "lendario")
    save(infinito_3: "true")
    save(cristais_missoes: "true")
    assert_equal [ "lendario", true, true ],
      [ @ereb.reload.tier, @ereb.infinito_3, @ereb.cristais_missoes ]
    save(tier: "mitico")
    assert_response :unprocessable_entity
    assert_equal "lendario", @ereb.reload.tier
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
```

`test/system/character_page_test.rb`:

```ruby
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
    click_link "Board"
    assert_selector "[data-board-target=card]", count: 2
  end

  test "power saves when the field is left, and the board shows it" do
    visit character_path(@ereb)
    wait_for_rerender(details) do
      fill_in "Power", with: "800"
      find("h1").click
    end
    assert_equal 800, @ereb.reload.power_k
    click_link "Board"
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

  test "ticks on the page save at once" do
    visit character_path(@ereb)
    click_button "Renak"
    assert_selector "button[aria-pressed=true]", text: "Renak"
    click_button "Lendário"
    assert_selector "button[aria-pressed=true]", text: "Lendário"
    click_button "TOD"
    assert_selector "##{dom_id(@ereb, :dungeons)} button[aria-pressed=true]", text: "TOD"
    @ereb.reload
    assert_equal [ %w[ renak ], "lendario", %w[ tod ] ], [ @ereb.titles, @ereb.tier, @ereb.dungeons_done ]
  end
end
```

- [ ] **Step 2: Run and see them fail**

Run: `bin/rails test test/controllers/character_page_test.rb`
Expected: errors, `undefined method 'character_path'`.

- [ ] **Step 3: Add the routes, the actions, the views, the stream template and the autosave controller.** Style the page in `character.css`.

- [ ] **Step 4: Run and see them pass**

Run: `bin/rails test && bin/rails test:system`
Expected: 0 failures, 0 errors.

- [ ] **Step 5: Commit**

```bash
git add app config test
git commit -m "Add the character page: power, trackers, titles, neighbours"
```

---

### Task 9: Gear and props

**Files:**
- Create: `app/controllers/pieces_controller.rb`, `app/views/characters/_gear.html.erb`, `app/views/pieces/gear.turbo_stream.erb`
- Modify: `config/routes.rb`, `app/views/characters/show.html.erb`, `app/assets/stylesheets/character.css`
- Test: `test/controllers/pieces_controller_test.rb`, additions to `test/system/character_page_test.rb`

**Interfaces:**
- Consumes: `Piece#toggle_owned!`, `#toggle_prop!`, `#applicable_props`, `Character#ordered_pieces` and counts.
- Produces:
  - Routes: `toggle_owned_piece_path(piece)`, `toggle_prop_piece_path(piece, key:)` (POST).
  - `PiecesController#toggle_owned`, `#toggle_prop`. A prop that does not apply to the piece => `head :not_found`. Both render the `pieces/gear` stream, which replaces `dom_id(character, :gear)` with `characters/_gear` for the freshly loaded character.
  - `characters/_gear` (local `character`), root `<section id=dom_id(character, :gear)>`: a heading with `Gear and props`, `<gear_count>/<gear_total>` and `<props_count>/<props_total>`; a table with one `<tr id=dom_id(piece)>` per `ordered_pieces`, the piece label in a `<th scope="row">`, a `Have` cell, one cell per `Catalog::PROPS`, and the row count `n/total`.
  - Each cell is a `button_to` with `aria-pressed` and both `title` and `aria-label` set to `<Piece label>: Have` or `<Piece label>: <Prop label>` (e.g. `Anel: Ataque`). Where a prop does not exist on the piece the cell shows `—` and has no button.
  - A piece the character lacks and an unticked prop must be easy to spot when scanning the table (the `missing` colour, not just absence).

- [ ] **Step 1: Write the failing tests**

`test/controllers/pieces_controller_test.rb`:

```ruby
require "test_helper"

class PiecesControllerTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  setup do
    @ereb = create_character
    @elmo = @ereb.pieces.find_by!(kind: "elmo")
    @anel = @ereb.pieces.find_by!(kind: "anel")
  end

  test "the page lists the fifteen pieces in catalog order with the props each can have" do
    get character_path(@ereb)
    assert_equal Catalog::PIECES.map(&:label),
      css_select("##{dom_id(@ereb, :gear)} tbody th[scope=row]").map { |cell| cell.text.strip }
    assert_select "##{dom_id(@elmo)} form[action*='/props/']", 5
    assert_select "##{dom_id(@anel)} form[action*='/props/']", 4
    assert_select "##{dom_id(@anel)} button[title=?]", "Anel: Ataque"
    assert_select "##{dom_id(@anel)} button[title=?]", "Anel: Back Attack", 0
  end

  test "ticking Have" do
    post toggle_owned_piece_path(@elmo), as: :turbo_stream
    assert_response :success
    assert @elmo.reload.owned
    assert_select "turbo-stream[action=replace][target=?]", dom_id(@ereb, :gear)
  end

  test "ticking a prop updates the row and the totals" do
    post toggle_prop_piece_path(@elmo, key: "ataque"), as: :turbo_stream
    assert_response :success
    assert @elmo.reload.prop?("ataque")
    assert_includes response.body, "1/5"
    assert_includes response.body, "1/72"
  end

  test "the heading carries the character's totals" do
    own(@ereb, %w[ elmo anel ])
    set_props(@ereb, "anel", %w[ ataque dano_critico acerto_critico ])
    get character_path(@ereb)
    assert_select "##{dom_id(@ereb, :gear)}", text: /2\/15/
    assert_select "##{dom_id(@ereb, :gear)}", text: /3\/72/
    assert_select "##{dom_id(@anel)}", text: /3\/4/
  end

  test "back attack on anel is refused" do
    post toggle_prop_piece_path(@anel, key: "back_attack"), as: :turbo_stream
    assert_response :not_found
    assert_equal [], @anel.reload.props
  end

  test "a prop that is not in the lists is refused" do
    post toggle_prop_piece_path(@elmo, key: "lifesteal"), as: :turbo_stream
    assert_response :not_found
    assert_equal [], @elmo.reload.props
  end

  test "a piece that does not exist is a 404" do
    post toggle_owned_piece_path(id: 0), as: :turbo_stream
    assert_response :not_found
  end
end
```

Add to `test/system/character_page_test.rb`:

```ruby
  test "gear and prop ticks save at once and reach the board" do
    visit character_path(@ereb)
    click_button "Elmo: Have"
    assert_selector "button[title='Elmo: Have'][aria-pressed=true]"
    click_button "Elmo: Ataque"
    assert_selector "button[title='Elmo: Ataque'][aria-pressed=true]"
    assert_selector "##{dom_id(@ereb, :gear)}", text: "1/72"
    click_link "Board"
    assert_selector "##{dom_id(@ereb, :card)}", text: "1/15"
    assert_selector "##{dom_id(@ereb, :card)}", text: "1/72"
  end
```

- [ ] **Step 2: Run and see them fail**

Run: `bin/rails test test/controllers/pieces_controller_test.rb`
Expected: errors, `undefined method 'toggle_owned_piece_path'`.

- [ ] **Step 3: Add the routes, `PiecesController`, `_gear`, the stream template; render `_gear` on the page.** At phone width the table may scroll sideways inside its own container; the page must not.

- [ ] **Step 4: Run and see them pass**

Run: `bin/rails test && bin/rails test:system`
Expected: 0 failures, 0 errors.

- [ ] **Step 5: Commit**

```bash
git add app config test
git commit -m "Add the gear and props grid"
```

---

### Task 10: Dev container and README

**Files:**
- Create: `.devcontainers/Dockerfile`, `.devcontainers/docker-compose.yml`, `.devcontainers/devcontainer.json`
- Modify: `test/application_system_test_case.rb`, `README.md`

**Interfaces:**
- Consumes: the finished app, `db/seeds.rb`, the system tests.
- Produces: `docker compose -f .devcontainers/docker-compose.yml up` gives a seeded app on `http://localhost:3000`, with its own database in the `gc_grind_db_data` volume.

Reference: `/Users/b1gb0ss/rails_apps/devcine/.devcontainers/` (read-only). Differences from it are deliberate and listed below.

- [ ] **Step 1: Write `.devcontainers/Dockerfile`**

Copy `devcine`'s Dockerfile with one change: remove the line `ENV RAILS_ENV="development"` and put this comment in its place:

```dockerfile
# RAILS_ENV is deliberately not set. Unset still means development for the server,
# and it lets `bin/rails test` pick the test environment instead of the real data.
```

- [ ] **Step 2: Write `.devcontainers/docker-compose.yml`**

```yaml
name: gc_grind
services:
  db:
    image: postgres:16
    volumes:
      - gc_grind_db_data:/var/lib/postgresql/data
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres
      POSTGRES_DB: gc_grind_development
    # devcine publishes 5432 to the host. Not here: this Mac's own Postgres already
    # listens on 5432, and web reaches db over the compose network.
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 2s
      timeout: 5s
      retries: 30
  web:
    build:
      context: ..
      dockerfile: .devcontainers/Dockerfile
    # Prepares the database on every start, so plain `docker compose up` works too.
    command: bash -c "rm -f tmp/pids/server.pid && bin/rails db:prepare && bin/rails server -b 0.0.0.0 -p 3000"
    volumes:
      - ../:/rails
    ports:
      - 3000:3000
    environment:
      DATABASE_URL: postgres://postgres:postgres@db
      SELENIUM_REMOTE_HOST: selenium
      SELENIUM_PORT: 4444
    depends_on:
      db:
        condition: service_healthy
      selenium:
        condition: service_started
    stdin_open: true
    tty: true
  selenium:
    image: selenium/standalone-chromium:latest
    ports:
      - "4444:4444"
    shm_size: 2g
    environment:
      - SE_NODE_SESSION_TIMEOUT=300
      - SE_NODE_OVERRIDE_MAX_SESSIONS=true
      - SE_NODE_MAX_SESSIONS=5
    volumes:
      - /dev/shm:/dev/shm

volumes:
  gc_grind_db_data:
```

Left out on purpose: `redis`, `REDIS_URL`, `DATABASE_CLEANER_ALLOW_REMOTE_DATABASE_URL` (this project uses none of them).

- [ ] **Step 3: Write `.devcontainers/devcontainer.json`**

```json
{
  "name": "gc_grind",
  "dockerComposeFile": "docker-compose.yml",
  "service": "web",
  "workspaceFolder": "/rails",
  "forwardPorts": [3000],
  "customizations": {
    "vscode": {
      "extensions": ["redhat.vscode-yaml", "Shopify.ruby-lsp"]
    }
  },
  "postCreateCommand": "bundle install && bin/rails db:prepare"
}
```

- [ ] **Step 4: Teach the system tests to use the `selenium` service**

In `test/application_system_test_case.rb`: when `ENV["SELENIUM_REMOTE_HOST"]` is present, drive a remote headless Chrome at `http://<SELENIUM_REMOTE_HOST>:<SELENIUM_PORT>` and make the Capybara server reachable from that container (`Capybara.server_host = "0.0.0.0"`, `Capybara.always_include_port = true`, and an app host of `http://#{IPSocket.getaddress(Socket.gethostname)}`). Rails resets the app host before each test, so set it in a `setup` block, not at class level. Otherwise keep the local headless Chrome from Task 6. Step 8 is the test of this.

- [ ] **Step 5: Build and start**

Stop any server you started on port 3000 first.

```bash
docker compose -f .devcontainers/docker-compose.yml build
docker compose -f .devcontainers/docker-compose.yml up -d
```

Expected: three services running. If `selenium` fails on the `/dev/shm` mount, remove that `volumes:` entry (`shm_size` already covers it) and start again.

- [ ] **Step 6: Check the app and its database**

```bash
until curl -fsS http://localhost:3000/up >/dev/null; do sleep 2; done
curl -s http://localhost:3000/ | grep -c 'data-board-target="card"'
docker compose -f .devcontainers/docker-compose.yml exec web bin/rails runner 'puts ActiveRecord::Base.connection_db_config.database, Character.count'
```

Expected: `25`, then `gc_grind_development` and `25`.

- [ ] **Step 7: Check a second start and that progress survives it**

```bash
C="docker compose -f .devcontainers/docker-compose.yml"
$C exec web bin/rails runner 'Character.find_by!(name: "EREB").update!(power_k: 751)'
$C kill web && $C down && $C up -d
until curl -fsS http://localhost:3000/up >/dev/null; do sleep 2; done
$C exec web bin/rails runner 'puts Character.find_by!(name: "EREB").power_k'
$C exec web bin/rails runner 'Character.find_by!(name: "EREB").update!(power_k: 750)'
```

Expected: the server comes back despite the stale `tmp/pids/server.pid` left by `kill`, and prints `751` (the volume kept it and the seeds did not overwrite it). The last line puts 750 back.

- [ ] **Step 8: Run the whole suite inside the container**

```bash
$C exec -e RAILS_ENV=test web bin/rails db:prepare
$C exec web bin/rails test:all
$C exec web bin/rails runner 'puts Character.count, Character.find_by!(name: "EREB").power_k'
```

Expected: 0 failures, 0 errors, system tests included (they use the `selenium` service); then `25` and `750`, proving the tests did not touch the development data.

- [ ] **Step 9: Stop it and check the Mac side is untouched**

```bash
$C down
rm -f tmp/pids/server.pid
git status --short
bin/rails runner 'puts Character.count'
```

Expected: only the new files (and possibly `Gemfile.lock` if Bundler added a Linux platform; keep that change). `25` from the Mac's own database. The `rm` matters: a pid file left by a killed container holds a small container pid that is alive on the Mac, and `bin/dev` would then refuse to start with "A server is already running". Say so in the README.

- [ ] **Step 10: Write `README.md`**

Replace the template text. Cover, briefly: what the app is; running on the Mac (`bin/setup` once, then `bin/dev`, `http://localhost:3000`); running in the container (the compose command; a dev-container tool needs the path `.devcontainers/devcontainer.json` because VS Code only auto-detects `.devcontainer`); **that the two keep separate progress and should not run at the same time**; what the three resets clear; how to add a dungeon, piece, prop or title (`app/models/catalog.rb`) and a character (`db/seeds/characters.yml`, then `bin/rails db:seed`); tests (`bin/rails test:all`, `bin/ci`); and the commands that erase progress and must not be run on real data (`bin/rails db:reset`, `db:drop`, `db:seed:replant`, `bin/setup --reset`, `docker compose down -v`).

- [ ] **Step 11: Commit**

```bash
git add .devcontainers README.md test/application_system_test_case.rb Gemfile.lock
git commit -m "Add the dev container and a README"
```

---

### Task 11: Whole-app check

**Files:**
- Modify: whatever the checks below turn up.

**Interfaces:**
- Consumes: everything.

- [ ] **Step 1: Run CI and the system tests on the Mac**

Run: `bin/ci && bin/rails test:system`
Expected: every CI step green (Rubocop, audits, Brakeman, tests, seed replant in test), then system tests with 0 failures. Fix what fails. Run `bin/rails test` once more afterwards: it must still pass with the 25 seeded characters the CI seed step left in the test database (Review Focus 3).

- [ ] **Step 2: Capture the two screens at two widths**

With a throwaway system test (do not commit it) that loads the seeds, save screenshots of the board and of EREB's page at 1440x900 and 390x844 into `tmp/screenshots/`, and open the four images.

- [ ] **Step 3: Check them against the spec**

- Board at 1440: several cards across; EREB reads `750K`, `Today · 1 left`, `This week · 0 left`, `Gear 13/15`, `missing: Máscara, Asas`, `Props 66/72`; the summary reads `Daily left 44/50`, `Weekly left 65/75`, `Props 242/1800`, `Pieces at 100% 29/375`.
- Daily and weekly dungeons read as two groups. A done chip is unmistakably different from one that is not, without relying on colour.
- The three reset buttons are distinguishable and Reset all is not the easiest to hit.
- Board at 390: one card across, no sideways scroll of the page, chips big enough to tap.
- Character page: missing pieces and unticked props stand out in the grid; Anel, Brinco and Piercing show `—` under Back Attack; at 390 only the table scrolls sideways.

Fix what falls short, re-run `bin/rails test:all`, and repeat Step 2 for anything changed.

- [ ] **Step 4: Leave the development database as imported**

Run: `bin/rails runner 'summary = AccountSummary.new(Character.ordered.includes(:pieces)); puts [ Character.count, summary.daily_left, summary.weekly_left, summary.props_count ].inspect'`
Expected: `[25, 44, 65, 242]`. If manual checking changed anything, put it back by hand (do not replant).

- [ ] **Step 5: Commit**

```bash
git status --short   # the throwaway screenshot test and tmp/screenshots must not be staged
git add -A app test
git commit -m "Polish after the whole-app check"
```
