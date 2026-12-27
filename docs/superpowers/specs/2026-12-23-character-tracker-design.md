# GC Grind: Grand Chase character tracker

Design, 2026-12-23. Status: approved by the player with the daily / weekly
reset split (their correction, folded in below).

## Why

The player keeps 25 Grand Chase characters in a Google Sheet with two tabs,
"Geral" and "Props e Items". Every week they tick off dungeons per character,
and over time they update each character's power, gear and gear props.

The sheet does the job badly in three ways. There is no way to jump to one
character. What a character still needs is spread over three blocks and a
second tab. And starting a new day or week means clearing dungeon cells by
hand, right next to cells that must never be cleared.

This app replaces the sheet. Success is: the player stops opening the sheet.

## Goals

1. Every character is a card on one page, and typing a name finds it.
2. A card shows, at a glance: power, the dungeons still to do today and this
   week, the gear pieces still missing, and how far along the props are.
3. Everything the sheet tracks can be edited, and each edit is saved the
   moment it is made. Progress survives restarts.
4. Three resets, each for every character at once: daily dungeons only,
   weekly dungeons only, or both. A reset marks its dungeons as not done and
   changes nothing else.
5. The app starts with what the sheet holds today.
6. The project gets a dev container set up like the one in the player's
   `devcine` project.

## Non-goals

- Login, accounts, more than one player, deploying it anywhere. It runs on
  the player's machine. The Kamal and production Docker files that came with
  the Rails template stay untouched.
- Resetting on a schedule, undoing a reset, a history of past days or weeks.
- Screens for editing the lists themselves (dungeons, pieces, props, titles)
  or for adding and removing characters. Those change in the code.
- Writing back to the Google Sheet, or importing from it a second time.
- Backing up or exporting progress. Once the sheet is retired the database
  is the only copy; a backup is a sensible later addition, not part of this.
- Using it from another device. It is opened on the machine that runs it.
  "Phone width" below means the layout holds up in a narrow window.
- The sheet's unlabeled checkbox ("did every weekly dungeon with this
  character"). The player said to leave it out for now. A card with 0 left
  already says the same thing.
- Character portraits or any game artwork. Cards are text.

## Anti-goals

These would make it a failure even if everything "works":

- Any reset touching power, gear, props, titles or any other kept value.
  The player's words: "never reset props, attributes, gears neither the
  power".
- A reset clearing dungeons outside its own group (Reset daily wiping a
  weekly tick, or the other way round).
- Running setup or seeds again overwriting progress already entered.
- A Save button, or any way to lose a tick by forgetting to save.
- The screen showing something as saved when the save failed.
- Ticking a dungeon being slower than in the sheet. It must be one click from
  the main page, and the page must keep its place (search text, filter,
  scroll) afterwards.

## What is tracked

Per character. Labels are the player's own words from the sheet.

| Thing | Values | Cleared by |
|---|---|---|
| Power ("ATAK TOTAL") | whole number of thousands, shown as `750K` | never |
| Daily dungeons: TOD, Calnat | done / not done, each | **Reset daily, Reset all** |
| Weekly dungeons: Abissal, Ilusões, Void 1/2/3, Void 4 | done / not done, each | **Reset weekly, Reset all** |
| Brinco/Piercing (at first "Lendário/Caos": Falta, Lendário or Caos) | Falta, Em progresso, Épicos, Dimensional or Caos | never |
| Infinito 3+ | yes / no | never |
| Infinito: Infinite Cycle | yes / no, apart from 3+ | never |
| Frag Infinito | a whole number, or empty | never |
| Cristais: Missões | yes / no | never |
| Títulos: Renak, Incubadora, Harkyon, Vazio 1 | yes / no, each | never |
| 17 pieces: Elmo, Cota, Calça, Luva, Bota, Capa, Arma, Diadema, Máscara, Asas, Facas, Escudo, Anel, Brinco, Piercing, Colar, Tornozeleira | has it / missing, each | never |
| Props on each of the first 15 pieces: Acerto Crítico, Dano Crítico, Ataque, Ataque Especial, Back Attack, MP | yes / no, each, up to what the piece holds | never |

A piece holds 5 props. Back Attack does not exist on Anel, Brinco and
Piercing, and those three hold 4. Colar and Tornozeleira have no props. So a
character has 12 x 5 + 3 x 4 = 72 props, and the account has 25 x 72 = 1800.

The player decided: in the dungeon columns FALTA means not done, and OK and
X both mean done. TOD and Calnat are daily; Abissal, Ilusões, Void 1/2/3 and
Void 4 are weekly. Every piece that takes props has the same ones to choose
from. The first five are the best ones to have; MP is a sixth a player may
prefer, and a piece cannot hold all six.

### Counts shown

- **Dungeons left** for a character, shown as two numbers: daily dungeons
  not done, out of 2, and weekly dungeons not done, out of 4.
- **Gear**: pieces the character has, out of 17, plus the names of the
  missing ones.
- **Props**: props ticked, out of 72. Props count whether or not the piece is
  marked as had. The sheet keeps those on separate tabs and they disagree in
  places (EREB's Máscara is FALTA on one tab and has 4 props on the other),
  so the app does not tie them together either.
- **Piece at 100%**: the piece holds as many props as it can (5, or 4 on
  Anel, Brinco and Piercing), whichever props they are. Colar and
  Tornozeleira have no props and are not counted here.
- **Account summary** (the sheet's "Resumo da conta"): daily dungeons left
  out of 50, weekly dungeons left out of 100, props out of 1800, pieces at
  100% out of 375.

All totals come from the lists and the number of characters. None are typed
in as fixed numbers. The sheet's own summary has a wrong formula for HOLY
(it shows 45/72 where the cells add up to 35/72); the app is the calculation
now, so that is not carried over.

## Screens

Two screens. Labels for game things are in Portuguese exactly as in the
sheet. Buttons and headings are in English.

### The board (home page)

A top bar with the search box, a "With dungeons left" filter, the account
summary and the three reset buttons. Below it, the 25 cards in sheet order
(later the wiki's order, and the player's to change: see "Decided during the
build").

```
GC Grind  [ search character... ] [ With dungeons left ]
                                  [ Reset daily ] [ Reset weekly ] [ Reset all ]
Daily left 44/50  ·  Weekly left 65/75  ·  Props 242/1800  ·  Pieces at 100% 29/375

+--------------------------------------+  +--------------------------------------+
| EREB                           750K  |  | UNO                           1200K  |
|                                      |  |                                      |
| TODAY · 1 left                       |  | TODAY · 1 left                       |
| [ TOD ] [x Calnat]                   |  | [ TOD ] [x Calnat]                   |
| THIS WEEK · 0 left                   |  | THIS WEEK · 0 left                   |
| [x Ilusões] [x Void 1/2/3] [x Void 4]|  | [x Ilusões] [x Void 1/2/3] [x Void 4]|
|                                      |  |                                      |
| GEAR · 13/15                         |  | GEAR · 15/15                         |
| missing: Máscara, Asas               |  | complete                             |
|                                      |  |                                      |
| PROPS · 66/72  ###########-          |  | PROPS · 45/72  #######-----          |
+--------------------------------------+  +--------------------------------------+
```

(These are the real numbers the app should show right after the import.
Both sketches were drawn before Abissal, Colar, Tornozeleira and MP: see
"Decided during the build".)

- Clicking a dungeon chip on a card flips it between done and not done right
  there. The card's "left" counts and the account summary update. Nothing
  else on the page moves.
- Daily and weekly dungeons are shown as two separate groups, so it is
  obvious which button clears which.
- Everything else on a card is read-only. Clicking the character's name, or
  the card's **Edit gear, props and power** button, opens that character's
  page. (The button was added after the first use: the name alone did not
  look like a way in, so the gear and props grid went unfound.)
- **Search** filters the cards as the player types: any part of the name,
  upper or lower case. An empty result says so. Clearing the box brings
  every card back.
- **With dungeons left** hides characters that have nothing left, daily or
  weekly. It combines with the search. (Later a row of chips, one for each
  dungeon: see "Decided during the build".)

### A character's page

Where everything about one character is edited. The title **GC Grind** sits
at the top left, where it is on the board, and clicking it goes back to the
board. (At first a **Board** button on the right did this; the player asked
for the title instead.)

```
GC Grind
< UNO                         EREB                          IRIS >

Power  [ 750 ] K

TODAY                                                             1 left
[ TOD ] [x Calnat]

THIS WEEK                                                         0 left
[x Ilusões] [x Void 1/2/3] [x Void 4]

PROGRESS
Lendário/Caos   ( Falta | Lendário | *Caos )
Infinito        [x 3+] [ Infinite Cycle ]
Frag Infinito   [      ]
Cristais        [x Missões]
Títulos         [ Renak ] [ Incubadora ] [ Harkyon ] [x Vazio 1]

GEAR AND PROPS                                             13/15 · 66/72
Piece      Have   Acerto C.  Dano C.  Ataque  Atq. Esp.  Back Atk
Elmo        x        x         x        x        x          x       5/5
Cota        x        x         x        x        .          x       4/5
...
Máscara     .        x         x        x        .          x       4/5
...
Anel        x        x         x        .        x          -       3/4
```

- Every tick, option and number saves as soon as it is changed. Numbers save
  when the player leaves the field or presses Enter.
- Power and Frag Infinito accept whole numbers from 0 up. Anything else is
  refused with a visible message and the old value stays.
- The arrows at the top go to the previous and next character in board
  order, so the player can walk the whole roster without going back.
- Missing things must stand out: a piece the character lacks and a prop that
  is not ticked should be easy to spot when scanning the grid.

### Resets

Three buttons on the board, named by the player. Each acts on every
character at once and asks before it does anything.

| Button | Marks as not done | Asks |
|---|---|---|
| Reset daily | TOD, Calnat | "Reset the daily dungeons (TOD, Calnat) for all 25 characters? Weekly dungeons, power, gear and props are not affected." |
| Reset weekly | Abissal, Ilusões, Void 1/2/3, Void 4 | "Reset the weekly dungeons (Abissal, Ilusões, Void 1/2/3, Void 4) for all 25 characters? Daily dungeons, power, gear and props are not affected." |
| Reset all | all six | "Reset all daily and weekly dungeons for all 25 characters? Power, gear and props are not affected." |

The dungeon names and the character count in those questions come from the
lists, so they stay right when a dungeon is added. After a reset the board
reloads and says which reset ran. The three buttons should not look alike
enough to be confused, and Reset all should not be the easiest one to hit
by accident.

## Starting data

Taken from the sheet as it was on 2026-12-23. The values are in the appendix
of this document and go into the repository as seed data. The app never
contacts Google.

- Names as in the sheet, trimmed, in the order of the "Geral" tab.
- Power: `>750K` becomes 750.
- Dungeons, pieces, titles, Infinito 3+, Missões: OK or X becomes yes, FALTA
  becomes no. (Two cells say `FALTA.` with a stray dot. They are FALTA.)
- Lendário/Caos: CAOS becomes Caos, FALTA becomes Falta.
- Frag Infinito: the sheet has X in every row, which is not a number. It
  starts empty.
- Which pieces a character has: the 12 gear columns of "Geral", ANEL from
  the first block, and Brinco and Piercing from the "Desmanche" block.
- Props: imported for UNO, EREB, IRIS, KALLIA, MARI and VEIGAS only. The
  other 19 characters carry one identical copied template in the sheet (the
  player confirmed it is a placeholder) and start with no props. The player
  will fill them in the app.

Seeds only add characters that do not exist yet. They never change a
character that is already there. Adding a new character later means adding
a line to the seed list and running seeds again.

## Approaches considered

1. **Columns copied from the sheet.** One database column per dungeon and
   per piece. Least to write today. Every new dungeon, piece or title means a
   database change, and the game has already added one mid-sheet (Void 4).
2. **Everything editable in the app.** Dungeons, pieces, props and titles as
   records with their own settings screens. The player could add "Void 5"
   alone. It roughly doubles the screens, for something that happens a few
   times a year.
3. **Lists in one file, progress in the database.** The lists live in one
   place in the code. The database stores, per character, which of those
   names are done or owned. Adding a dungeon is one line. The dungeon ticks
   sit in their own field, so a reset writes to that field and cannot reach
   anything else.

**Chosen: 3.** The player described outcomes and left the how to the
builder, so this is the builder's call, not something the player picked.
It keeps every reset safe by construction and makes the changes the game is
likely to bring cheap, without building settings screens nobody asked for.

Also rejected: a single-page JavaScript app with a JSON API (the project
already ships Hotwire, and nothing here needs more), and keeping progress in
the browser only (the project is set up with Postgres, and a database is the
safer place for a year of progress).

## How it is built (builder's calls)

- **Stack:** what the repository already has. Rails 8.1, Postgres, Turbo and
  Stimulus through importmap, plain CSS through Propshaft. No Node build
  step, no CSS framework, and no new gems expected.
- **Pages** are rendered by Rails. Each tick is a small request, and the
  response swaps just the parts that changed (Turbo). Search and the filter
  run in the browser over the cards already on the page (Stimulus); with 25
  cards there is nothing to ask the server.
- **The lists** (dungeons, pieces, props, titles, the Lendário/Caos options)
  live in one file. Each entry has a stable key and the label shown. Each
  dungeon also says whether it is daily or weekly. Pieces also say which
  props do not apply to them. A stored key that is no longer in the list is
  ignored, not an error.
- **Data shape:** two tables.
  - `characters`: name (unique; later unique within a profile, see
    "Profiles" under "Decided during the build"), position, power in thousands, the list of
    dungeons currently done (daily and weekly together), Lendário/Caos,
    Infinito 3+, Frag Infinito, Cristais Missões, the list of titles held.
  - `pieces`: one row per character per piece (15 each, created with the
    character): which piece, whether the character has it, the list of
    props it has.
  - The lists of names are Postgres array columns holding keys from the
    lists file.
- **Resets** take the daily dungeons, the weekly dungeons, or all of them
  out of the dungeons-done list on every character, in one transaction.
  Which dungeons belong to which reset is read from the lists file. The
  dungeons-done list is the only field reset code writes to, and resets are
  the only code that writes to more than one character.

## Dev container

A `.devcontainers/` folder (same name as in `devcine`) with the same three
files, adapted:

- `Dockerfile`: as in `devcine`. Ruby 3.4.7 slim, development environment,
  Postgres client, Chromium for system tests, gems installed, the app's
  `bin/docker-entrypoint`, Rails server on `0.0.0.0:3000`. One line
  differs: `devcine` sets `RAILS_ENV=development` in the image, and this one
  leaves it unset. The server still runs in development, and nothing run
  inside the container inherits a forced environment.
- `docker-compose.yml`: project name `gc_grind`.
  - `db`: `postgres:16`, database `gc_grind_development`, user and password
    `postgres`, a named volume `gc_grind_db_data`.
  - `web`: built from that Dockerfile, the repository mounted at `/rails`,
    port 3000, `DATABASE_URL=postgres://postgres:postgres@db`, and the same
    Selenium variables as `devcine`.
  - `selenium`: as in `devcine`.
  - Left out, because this project does not use them: the `redis` service,
    `REDIS_URL`, and the database_cleaner variable.
- `devcontainer.json`: as in `devcine` with the name changed. The
  post-create command also prepares the database
  (`bundle install && bin/rails db:prepare`) so the container opens with the
  25 characters already in it.

`config/database.yml` is not changed. On the Mac the app keeps using the
local Postgres. Inside the container `DATABASE_URL` supplies the host and
login, and the database names still come from `database.yml`.

**Two ways to run, two separate databases.** Started on the Mac
(`bin/dev`), progress lives in the Mac's Postgres. Started in the
container, it lives in the `gc_grind_db_data` volume. They do not share
progress: something ticked in one does not appear in the other, and the one
not used keeps showing the sheet's starting state. Both must work on their
own and both start with the 25 characters. The README says how to start
each and states plainly that they are separate. (Builder's call. Flagged
for the player below.)

The container must prepare its own database however it is started. The
post-create command only runs under a dev-container tool, and `devcine`'s
server command does not trigger the prepare step in `bin/docker-entrypoint`.
So bringing the stack up with plain
`docker compose -f .devcontainers/docker-compose.yml up` must also end with
a migrated, seeded database and a running server, including on a second
start (a stale `tmp/pids/server.pid` in the mounted folder must not block
it).

Two things specific to this machine. A local Postgres already listens on
5432, which `devcine` publishes to the host, so here `db` does not publish
it; `web` reaches it over the compose network anyway. And VS Code only
auto-detects a folder named `.devcontainer` (singular); the plural name is
kept because that is what the player asked for and uses.

Three more differences from `devcine`, decided during the build (builder's
calls):

- The published ports (3000 for the app, 4444 for Selenium) are bound to
  `127.0.0.1`. `devcine` publishes them on every network interface. This app
  has no login and is only opened on the machine that runs it, so nothing
  else on the network should be able to reach it or drive that browser.
- Tests inside the container run with five parallel workers
  (`PARALLEL_WORKERS`), because each worker needs its own browser session
  and the Selenium service allows five.
- Docker's full name for the volume is `gc_grind_gc_grind_db_data`: Compose
  puts the project name in front of the `gc_grind_db_data` key.

The test suite must never run against development data. `bin/rails test`
always runs in the test environment (Rails 8.1 forces it); the test helper
also aborts in any other environment, which covers a test file run
directly. Tests start from an empty test database even if a seed run left
characters in it. Inside the container the test database has to be created
once per new volume (`RAILS_ENV=test bin/rails db:prepare`); starting the
stack creates only the development one.

## Testing and checking

- Tests with the Minitest setup already in the repository.
- Counts: props out of 72 with Back Attack excluded on the three pieces,
  missing gear, daily and weekly dungeons left, the account summary.
- Resets, each of the three: its own dungeons become not done for every
  character, the other group's ticks are still there (for Reset daily and
  Reset weekly), and power, pieces, props, titles and the other kept values
  are exactly what they were.
- Each kind of edit saves and shows the new state; bad numbers are refused.
- Seeds: totals match the appendix (EREB 66/72, account props 242/1800), and
  running seeds twice changes nothing.
- One browser-driven test of the main loop: search for a character, tick a
  daily and a weekly dungeon, Reset daily and see only the daily tick go,
  then Reset weekly. It uses local headless Chrome, or the `selenium`
  service when the Selenium variables are set.
- Before calling it done the builder runs the app, looks at the board and a
  character page in a real browser at desktop and phone width, and brings
  the dev container up and loads the board from it.

## Left to the builder

- The look. Direction only: dark, dense, readable from a second monitor
  while playing. Done is clearly different from not done; missing gear and
  unticked props are easy to spot. Cards flow in a grid, several across on a
  desktop, one across on a phone.
- File names, routes, URLs, how the character page is addressed.
- How Turbo is used to swap the changed parts.
- Whether prev/next wraps around at the ends.
- Whether a card disappears immediately when its last dungeon is ticked
  while "With dungeons left" is on. Either is fine.
- Keyboard niceties in the search box (Esc to clear, Enter to open a single
  match).

## Decided during the build

Builder's calls made while building and reviewing. Each is cheap to change.

- **A tick says what the player wants**, done or not done, not "flip it".
  A click from an out-of-date view (a second tab, say) then does what the
  screen showed instead of the opposite.
- **A tick never hides a card.** With "With dungeons left" on, a card whose
  last dungeon was just ticked stays where it is, reading 0 left, until the
  filter or the search changes or the page reloads. A card vanishing under
  the pointer invites a click on the wrong character.
- **Going Back reloads the page.** The browser's Back button always shows
  what is stored. The search text and the filter start empty again, as they
  do after the `Board` link.
- **Previous and next do not wrap** at the ends of the roster.
- **Numbers.** Power goes up to 99999 and Frag Infinito up to 999999. A bad
  number is refused in the browser, with its message beside the field in
  space that is always reserved, so nothing on the page moves; the server
  refuses it too. A number whose save got no answer goes back to the stored
  value. A bad number followed at once by leaving the page is dropped
  without a message.
- **The "Could not save" banner** appears only when a save got no answer,
  not when a page failed to load. A reply that says the server broke shows
  the error page instead, so nothing reads as saved.
- **The reset buttons** show the player's chosen icon (two arrows in a
  circle) instead of words: the icon and "1d" for Reset daily, the icon and
  "1w" for Reset weekly, the icon alone for Reset all. The full name is each
  button's tooltip and spoken name, and the question each one asks still
  names what it clears. Reset all stays red, last and apart. A reset whose
  group has no dungeons changes nothing.
- **The look follows `DESIGN.md`**, which the player added after the first
  use: canvas `#16171d`, hairline rules instead of floating cards (the
  board and a character's page are ruled grids of cells), white headlines
  in Inter Tight, Inter for everything else, small uppercase mono labels,
  8px corners, 38px controls. Readings where it says nothing about an app
  like this one: violet is the one colour and means done (a violet ring and
  tick on a done chip, a violet tick in the gear grid, the props bar); an
  empty white box is what is still missing; Lendário/Caos is drawn as its
  tabs. Kept from before although it is not in the reference: red for
  errors and Reset all, 44px controls on touch screens, and 14px controls
  so that three weekly chips fit one cell.
- **GC Grind is centred** in the top bar on both screens, and the app is
  checked on a phone: at 390px and 320px wide neither screen scrolls
  sideways and everything to tap is at least 44px tall. "Using it from
  another device" stays outside what the app sets up; the README says how
  to reach it from a phone.
- **Character pictures** were asked for after the first use: the small one
  from the wiki's character list on each card, the large one on the
  character's page. They are files in the app named after the character
  (`<name>-icon.png`, `<name>-art.png`), served by the app and fetched
  lazily; a character without them is shown without. The icon is part of
  the link on the card. The artwork has its own cell, first on the page,
  and is drawn whole inside it whatever its shape, so a tall one does not
  push the gear grid down. Name differences are the wiki's: Holy is Lime,
  Lupus is Rufus, Rey is Ley, Lin is Rin, Azin is Asin. Appendix A5 lists
  the wiki file behind each picture. Ereb is not on the list page; of the
  two small pictures on his own page the app uses the one drawn like the
  other icons.
- **Infinite Cycle** was added by the player after the first use, as a second
  tick in the Infinito row. It is not in the sheet, so it starts as "no" for
  everyone. It and 3+ do not depend on each other: either, both or neither
  can be on. Like the rest of the Progress panel it is never reset.
- **The order of the board** was the sheet's at first. The player then asked
  for the order of the wiki's character list (Elesis, Lire, Arme … Iris,
  then Ereb) and to be able to change it: a card is dragged by a handle with
  the player's chosen icon, with a mouse or a finger, or moved one place with
  the arrow keys while the handle has the focus. Every move is saved at once
  as the card's place among all cards, one request after the other; a save
  that fails puts the board back in the order that is kept. The player named
  the tools: `acts_as_list` keeps the `position` column and SortableJS does
  the dragging. One migration put the existing characters in the wiki's
  order; it changes nothing but the position.
- **Profiles** were asked for after the first use: the characters are scoped
  by profile, with a screen to log in with a profile and to make a new one.
  The player's words: usernames are all lower case in the database and
  unique, and no passwords are asked for. So:
  - A profile is a username. It is trimmed and put in lower case before it
    is stored or looked up; the table has a unique index and a check that
    the stored name is lower case. Builder's call: only letters, numbers,
    dots, dashes and underscores, at most 30, so that "lower case" means
    one thing.
  - Every character belongs to a profile. Names are unique within a profile
    and the order (`acts_as_list`) is per profile. A new profile gets every
    character of the game, in the game's order, with nothing done; the list
    of the game's characters moved into the lists in code for that.
  - Everything is shown and changed through the logged-in profile: another
    profile's character or piece is "not found", and the three resets clear
    only the logged-in profile's dungeons.
  - The first screen has two forms, each with one field: log in, and new
    profile. The player chose a typed username over a list of profiles to
    pick from. The browser keeps the profile in a signed cookie until it is
    switched; the profile's name at the end of the board's top bar is the
    button that switches.
  - The characters that existed went to the profile `b1gb0ss`, the name the
    player chose; one migration did it and changed nothing else about them.
    The seed file's progress belongs to that profile too.
  - With no passwords, profiles keep players apart and protect nothing: the
    README says so.
- **Filters by dungeon.** The player asked to narrow the board by dungeon
  (who still has Abissal, TOD, each Void, Ilusões to do) and whether a
  checkbox was the right control. It became a row of buttons that stay
  pressed, "Still to do", under the summary: Any dungeon, which is the old
  "With dungeons left" checkbox, then one for each dungeon in the lists,
  Calnat included.
  - They look like the dungeon ticks without the box, so that pressing one
    does not read as marking something done.
  - Builder's call: with several pressed, a character stays if it has any
    of those dungeons left, as "With dungeons left" already meant for all
    of them. Any dungeon and the dungeons' own chips take each other's
    place, since together they would say nothing more than Any dungeon.
  - Nothing pressed shows everyone. Nothing about the chips is saved: a
    reload, or coming back to the board, starts with none pressed, as the
    checkbox did. "A tick never hides a card" holds for them too.
  - On a phone the chips go under their label and sit closer together, so
    the seven take two lines on the common widths.
- **Importing the spreadsheet.** The player asked to import the sheet, "to
  not be so heavy and to avoid many errors", and which format is better. The
  sheet's layout stays that of the second sheet.
  - Decided by the player: an Excel file (.xlsx), since one download holds
    both tabs where CSV is a file a tab. X means no, the same as FALTA. The
    Brinco/Piercing choice takes the sheet's grades (Falta, Em progresso,
    Épicos, Dimensional, Caos) in place of Falta, Lendário, Caos. Props are
    imported for all 25: the rows that were a copied placeholder in the
    first sheet are real now.
  - Three steps: choose the file; a page that says what would change,
    character by character, and names each cell that could not be read;
    then one button that asks first and makes every change or none. The
    page carries the reading to the last step signed, for an hour, so what
    is applied is what was shown to that profile.
  - The sheet wins wherever it says something. An empty cell says nothing.
    What the sheet has no column for stays, MP included while the piece
    has room. Characters are matched by name; none is made or removed.
  - Tabs and columns are found by their headings, not by their names or
    letters, and hidden tabs are passed over: the sheet keeps its old
    layout in a hidden one.
  - Builder's calls: a piece is had when its cell has anything but FALTA
    or X (OK, the piece's name, the number under ARMA to CAPA). Brinco and
    Piercing are had with the grades Épicos, Dimensional and Caos, not
    with Falta or Em progresso. The DESMACHE block is not read: every
    character has X there while all of them have a grade, so it is not
    whether they have the pieces. The dungeon columns are not read: an
    import would wipe the ticks made in the app.
  - No new gem: an .xlsx is a zip of XML, read with rubyzip and Nokogiri,
    which the bundle already had. The app still never contacts Google.
  - The file comes from whoever can reach the app, so what it can make
    the app do is bounded: its size, what it unpacks to, its tabs, cells
    and characters, and the problems listed.
  - There is no undo. The README says to back up before a big import.
- **Back to the initial order.** The player asked for a button that puts
  every card back in the initial order, asking first with the words "Are
  you sure you wanna reorder all positions?" so that a slip does no harm,
  and gave its icon (three staggered bars, Font Awesome Free).
  - The initial order is the game's, the one a new profile starts with. A
    character the lists do not name goes after the others, in the order it
    had. Nothing but the places changes, in one statement, and only on the
    board of the profile that is logged in.
  - Builder's call: the button is beside the search, with the icon alone
    and its name as the tooltip, away from the resets so that it is not
    hit by someone aiming at one of those. Afterwards the board says "The
    board is back in its initial order."
  - There is no undo: the order the player made is not kept anywhere.
- **Tick for several.** The player asked to tick dungeons for a batch of
  characters, because the ones played in one sitting (Dio, Arme and Holy,
  say) are far apart on the board.
  - Builder's call: they are chosen by name in one place, not with a box on
    each card. A line under the chips, "Tick for several", opens to every
    character as a small button with its icon, and the dungeons below. So
    nobody has to be scrolled to or searched for, which was the complaint.
    A box on each card would also not fit the card's header on a phone.
  - A dungeon's box is ticked when everyone chosen has done it, and shows a
    dash when only some have. Pressing it marks the dungeon done for all of
    them, or not done when all of them had it. As everywhere, the request
    says done or not done, never "flip".
  - One request marks them all, inside one transaction. A character that
    does not exist or is another profile's stops it before anybody is
    marked.
  - Asked for after the first use: a "Select all" button beside the count.
    It chooses every character of the board, hidden or not, and is there
    while somebody is not chosen; "Clear" is there while somebody is.
  - Who is chosen lives in the page: a reload starts with nobody, and the
    line starts closed. The choice does not depend on what the search or
    the chips hide, and a tick for several does not bring a hidden card
    back.
- **The second sheet (2026-12-27).** The player sent a newer sheet and asked
  for what it has that the app did not: Colar, Tornozeleira, the Abissal
  dungeon, and MP among the props.
  - **Abissal** is a weekly dungeon, done or not done like the others. It
    comes first among the week's, as in the sheet. Reset weekly clears it.
  - **Colar and Tornozeleira** are two more pieces, after Piercing. The
    sheet writes a name and a level in their cells ("CHAMAS INFERNAIS 1");
    the player said that status need not be shown, so each is a Have tick.
    They have no props: the sheet's props tab does not list them. They
    count in the gear, now out of 17, and not in the props or the pieces at
    100%. A migration gave the characters that existed a row for each, not
    owned, and changed nothing else.
  - **MP** is a sixth prop on every piece that takes props. The player's
    rule: a piece cannot hold all six, so one with its five is at 100% and
    no percentage goes down because MP exists. So each piece says how many
    props it holds, and that number is what its count is out of: 5, and 4
    on Anel, Brinco and Piercing, which have no Back Attack. A character's
    props stay out of 72.
  - The app refuses one prop more than a piece holds, with the reason. On
    a full piece the box of the prop left over is disabled, so a swap is
    untick one, tick the other. A line above the grid says the rule.
  - Not taken from the second sheet, because the player did not ask: the
    CORE and ATK+AS columns, the names written in the Brinco/Piercing and
    Anel columns, Frag Caos, and the numbers under each piece. Calnat stays
    a daily dungeon although that sheet's first tab no longer has it: the
    player was asked and said to keep it. None
    of the sheet's values were copied into the player's profile or into the
    seed file.
- **Seed file.** An unknown key stops the seed run with a message that names
  the character, and so does a piece listed with more props than it holds.
  A new character goes to the end of the board wherever its
  entry is in the file, so the order the player chose is never disturbed;
  the order of the file decides only on an empty database. Since the order
  became the player's to change, a renamed entry is no longer refused: it
  makes a second character under the new name.
- **Adding a gear piece** to the lists needs one command so existing
  characters get a row for it. The README has it.
- **Tests** refuse to run in any environment but test, and against any
  database whose name does not start with `gc_grind_test`.

Waiting for the player, found while checking the template, not part of this
design: the project's Ruby version (3.4.7) is flagged by Brakeman and wants
3.4.13 or later, so `bin/ci` ends red at that step; and the unused template
gem `image_processing` is flagged by a current gem advisory database.

## Readings the player still has to confirm

The builder made these from the sheet alone. Each is cheap to change.

1. **The bottom block of "Geral".** Frag Infinito is a number the player
   types. "Desmanche: Brinco, Piercing" means the character has that piece,
   so those two join the other 13 pieces. Cristais Missões is a yes / no.
   None of the three is cleared by any reset.
2. **Lendário/Caos** is a three-way choice (Falta, Lendário, Caos) and is
   not cleared by any reset. (Settled on 2026-12-27: the player chose the
   second sheet's grades instead. See "Importing the spreadsheet".)
3. **The container and the Mac keep separate progress.** If the player
   wants one shared database instead, the compose file changes.
4. **Props are imported for six characters, not three.** The player named
   MARI, UNO and EREB as the ones they started. IRIS, KALLIA and VEIGAS also
   differ from the copied template, so they are imported too. Without those
   three the starting totals would be 139/1800 props and 18/375 pieces at
   100%.
5. **Anel, Brinco and Piercing hold 4 props.** The player gave 5 as the
   most a piece can have and began an exception for these three without
   finishing the sentence. The builder kept their count out of 4, as it
   was, so that a ring with its four best props stays at 100%. If they
   hold 5, it is one number per piece in the lists.
6. **Colar and Tornozeleira have no props**, and their names and levels in
   the sheet are not kept: only whether the character has the piece.
7. **Nothing from the second sheet was imported**: the new pieces start as
   missing and Abissal as not done for everyone.

## Appendix: the sheet on 2026-12-23

`Y` is yes (OK or X in the sheet), `-` is no (FALTA), `n/a` does not exist.

### A1. Power and dungeons (TOD and Calnat are daily, the rest weekly)

| # | Name | Power (K) | TOD | Calnat | Ilusões | Void 1/2/3 | Void 4 |
|---|---|---|---|---|---|---|---|
| 1 | EREB | 750 | - | Y | Y | Y | Y |
| 2 | UNO | 1200 | - | Y | Y | Y | Y |
| 3 | IRIS | 500 | - | - | - | - | - |
| 4 | KALLIA | 150 | - | - | - | - | - |
| 5 | MARI | 1250 | - | Y | - | Y | - |
| 6 | VEIGAS | 150 | - | - | - | - | - |
| 7 | AI | 700 | - | Y | - | - | - |
| 8 | DECANE | 300 | - | - | - | - | - |
| 9 | ELESIS | 250 | - | - | - | - | - |
| 10 | LIRE | 150 | - | - | - | - | - |
| 11 | ARME | 550 | - | - | - | - | - |
| 12 | SIEGHART | 150 | - | - | - | - | - |
| 13 | JIN | 250 | - | - | - | - | - |
| 14 | LASS | 150 | - | - | - | - | - |
| 15 | DIO | 1000 | - | Y | Y | Y | Y |
| 16 | ZERO | 200 | - | - | - | - | - |
| 17 | LUPUS | 200 | - | - | - | - | - |
| 18 | HOLY | 1150 | - | Y | - | - | - |
| 19 | REY | 300 | - | - | - | - | - |
| 20 | AMY | 600 | - | - | - | - | - |
| 21 | RONAN | 150 | - | - | - | - | - |
| 22 | RYAN | 150 | - | - | - | - | - |
| 23 | AZIN | 150 | - | - | - | - | - |
| 24 | LIN | 150 | - | - | - | - | - |
| 25 | EDEL | 450 | - | - | - | - | - |

### A2. Kept trackers

| Name | Lendário/Caos (raw) | Infinito 3+ | Frag Infinito (raw) | Renak | Incubadora | Harkyon | Vazio 1 | Missões |
|---|---|---|---|---|---|---|---|---|
| EREB | CAOS | Y | X | - | - | - | Y | Y |
| UNO | CAOS | Y | X | Y | - | - | Y | Y |
| IRIS | FALTA | - | X | - | - | - | Y | Y |
| KALLIA | FALTA | - | X | - | - | - | Y | Y |
| MARI | CAOS | Y | X | Y | - | - | Y | Y |
| VEIGAS | FALTA | - | X | - | - | - | Y | Y |
| AI | CAOS | Y | X | - | - | - | Y | Y |
| DECANE | FALTA | - | X | - | - | - | Y | Y |
| ELESIS | FALTA | - | X | - | - | - | Y | Y |
| LIRE | FALTA | - | X | - | - | - | Y | Y |
| ARME | FALTA | - | X | - | - | - | Y | Y |
| SIEGHART | FALTA | - | X | - | - | - | Y | Y |
| JIN | FALTA | - | X | - | - | - | Y | Y |
| LASS | FALTA | - | X | - | - | - | Y | Y |
| DIO | CAOS | Y | X | Y | - | - | Y | Y |
| ZERO | FALTA | - | X | - | - | - | Y | Y |
| LUPUS | FALTA | - | X | - | - | - | Y | Y |
| HOLY | FALTA | Y | X | Y | - | - | Y | Y |
| REY | FALTA | - | X | - | - | - | Y | Y |
| AMY | FALTA | - | X | - | - | - | Y | Y |
| RONAN | FALTA | - | X | - | - | - | Y | Y |
| RYAN | FALTA | - | X | - | - | - | Y | Y |
| AZIN | FALTA | - | X | - | - | - | Y | Y |
| LIN | FALTA | - | X | - | - | - | Y | Y |
| EDEL | FALTA | - | X | - | - | - | Y | Y |

### A3. Pieces the character has

| Name | Elmo | Cota | Calça | Luva | Bota | Capa | Arma | Diadema | Máscara | Asas | Facas | Escudo | Anel | Brinco | Piercing |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| EREB | Y | Y | Y | Y | Y | Y | Y | Y | - | - | Y | Y | Y | Y | Y |
| UNO | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y |
| IRIS | Y | Y | Y | Y | Y | Y | Y | - | - | - | - | - | Y | Y | Y |
| KALLIA | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| MARI | Y | Y | Y | Y | Y | Y | Y | - | - | - | - | - | Y | Y | Y |
| VEIGAS | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| AI | Y | Y | Y | Y | Y | Y | Y | - | - | - | - | - | Y | Y | Y |
| DECANE | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| ELESIS | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| LIRE | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| ARME | Y | Y | Y | Y | Y | Y | Y | - | - | - | - | - | Y | Y | Y |
| SIEGHART | - | - | - | - | - | - | - | - | - | - | - | - | Y | Y | Y |
| JIN | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| LASS | - | - | - | - | - | - | - | - | - | - | - | - | Y | Y | Y |
| DIO | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y | Y |
| ZERO | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| LUPUS | - | - | - | - | - | - | Y | - | - | - | - | - | Y | Y | Y |
| HOLY | Y | Y | Y | Y | Y | Y | Y | - | - | - | - | - | Y | Y | Y |
| REY | - | - | - | - | - | - | Y | - | - | - | - | - | - | Y | Y |
| AMY | Y | Y | Y | Y | Y | Y | Y | - | - | - | - | - | - | Y | Y |
| RONAN | - | - | - | - | - | - | Y | - | - | - | - | - | - | Y | Y |
| RYAN | - | - | - | - | - | - | - | - | - | - | - | - | - | Y | Y |
| AZIN | - | - | - | - | - | - | - | - | - | - | - | - | - | Y | Y |
| LIN | - | - | - | - | - | - | - | - | - | - | - | - | - | Y | Y |
| EDEL | Y | Y | Y | Y | Y | Y | Y | - | - | - | - | - | - | Y | Y |

### A4. Props (only the six characters whose props were filled in by hand)

| Name | Piece | Acerto Crítico | Dano Crítico | Ataque | Ataque Especial | Back Attack |
|---|---|---|---|---|---|---|
| UNO | Elmo | Y | Y | Y | Y | Y |
| UNO | Cota | Y | Y | Y | Y | - |
| UNO | Calça | Y | Y | Y | Y | Y |
| UNO | Luva | Y | Y | Y | Y | Y |
| UNO | Bota | Y | Y | Y | Y | Y |
| UNO | Capa | Y | Y | Y | Y | - |
| UNO | Arma | Y | Y | Y | Y | Y |
| UNO | Diadema | - | - | - | - | - |
| UNO | Máscara | - | - | - | - | - |
| UNO | Asas | - | - | - | - | - |
| UNO | Facas | - | - | - | - | - |
| UNO | Escudo | - | - | - | - | - |
| UNO | Anel | Y | Y | Y | Y | n/a |
| UNO | Brinco | Y | Y | Y | Y | n/a |
| UNO | Piercing | Y | Y | Y | Y | n/a |
| EREB | Elmo | Y | Y | Y | Y | Y |
| EREB | Cota | Y | Y | Y | - | Y |
| EREB | Calça | Y | Y | Y | Y | - |
| EREB | Luva | Y | Y | Y | Y | Y |
| EREB | Bota | Y | Y | Y | Y | Y |
| EREB | Capa | Y | Y | Y | Y | - |
| EREB | Arma | Y | Y | Y | Y | Y |
| EREB | Diadema | Y | Y | Y | Y | Y |
| EREB | Máscara | Y | Y | Y | - | Y |
| EREB | Asas | Y | Y | Y | Y | - |
| EREB | Facas | Y | Y | Y | Y | Y |
| EREB | Escudo | Y | Y | Y | Y | Y |
| EREB | Anel | Y | Y | - | Y | n/a |
| EREB | Brinco | Y | Y | Y | Y | n/a |
| EREB | Piercing | Y | Y | Y | Y | n/a |
| IRIS | Elmo | Y | Y | Y | Y | Y |
| IRIS | Cota | Y | Y | Y | Y | Y |
| IRIS | Calça | Y | Y | Y | Y | Y |
| IRIS | Luva | Y | Y | Y | Y | Y |
| IRIS | Bota | Y | Y | Y | Y | Y |
| IRIS | Capa | Y | Y | Y | Y | Y |
| IRIS | Arma | Y | Y | Y | Y | Y |
| IRIS | Diadema | - | - | - | - | - |
| IRIS | Máscara | - | - | - | - | - |
| IRIS | Asas | - | - | - | - | - |
| IRIS | Facas | - | - | - | - | - |
| IRIS | Escudo | - | - | - | - | - |
| IRIS | Anel | Y | Y | Y | Y | n/a |
| IRIS | Brinco | - | - | - | - | n/a |
| IRIS | Piercing | - | - | - | - | n/a |
| KALLIA | Elmo | Y | Y | Y | Y | Y |
| KALLIA | Cota | Y | Y | Y | - | - |
| KALLIA | Calça | Y | Y | Y | Y | Y |
| KALLIA | Luva | Y | Y | - | Y | Y |
| KALLIA | Bota | Y | Y | Y | - | - |
| KALLIA | Capa | Y | Y | - | Y | Y |
| KALLIA | Arma | Y | Y | Y | - | Y |
| KALLIA | Diadema | - | - | - | - | - |
| KALLIA | Máscara | - | - | - | - | - |
| KALLIA | Asas | - | - | - | - | - |
| KALLIA | Facas | - | - | - | - | - |
| KALLIA | Escudo | - | - | - | - | - |
| KALLIA | Anel | Y | Y | - | Y | n/a |
| KALLIA | Brinco | - | - | - | - | n/a |
| KALLIA | Piercing | - | - | - | - | n/a |
| MARI | Elmo | - | Y | Y | Y | Y |
| MARI | Cota | Y | Y | Y | Y | Y |
| MARI | Calça | Y | Y | Y | Y | - |
| MARI | Luva | Y | - | Y | Y | Y |
| MARI | Bota | Y | Y | - | - | - |
| MARI | Capa | Y | Y | - | - | - |
| MARI | Arma | Y | Y | - | Y | Y |
| MARI | Diadema | - | - | - | - | - |
| MARI | Máscara | - | - | - | - | - |
| MARI | Asas | - | - | - | - | - |
| MARI | Facas | - | - | - | - | - |
| MARI | Escudo | - | - | - | - | - |
| MARI | Anel | Y | Y | - | Y | n/a |
| MARI | Brinco | - | - | - | - | n/a |
| MARI | Piercing | - | - | - | - | n/a |
| VEIGAS | Elmo | Y | - | Y | Y | Y |
| VEIGAS | Cota | Y | - | Y | Y | Y |
| VEIGAS | Calça | Y | Y | Y | - | - |
| VEIGAS | Luva | Y | - | Y | Y | Y |
| VEIGAS | Bota | Y | Y | Y | Y | Y |
| VEIGAS | Capa | Y | Y | Y | Y | - |
| VEIGAS | Arma | Y | Y | - | - | Y |
| VEIGAS | Diadema | - | - | - | - | - |
| VEIGAS | Máscara | - | - | - | - | - |
| VEIGAS | Asas | - | - | - | - | - |
| VEIGAS | Facas | - | - | - | - | - |
| VEIGAS | Escudo | - | - | - | - | - |
| VEIGAS | Anel | - | - | - | - | n/a |
| VEIGAS | Brinco | Y | Y | Y | - | n/a |
| VEIGAS | Piercing | Y | Y | Y | - | n/a |

Totals to check the import against: UNO 45/72, EREB 66/72, IRIS 39/72, KALLIA 31/72, MARI 28/72, VEIGAS 33/72.

The other 19 characters all carry one identical copied template in the sheet (verified identical) and start with no props.


### A5. Where each picture came from (saved 2026-12-26)

Files of the Grand Chase wiki: the pt-br wiki's character list for all but
Ereb, the English wiki's Ereb page for him. Each is kept as the wiki's image
host served it, except Ereb's two: `Awakening Ereb 2.png` is the wiki's 800px
rendering of a 4000px original, and `Erebj.png` has its empty margin cut off.

| Character | Icon (`<name>-icon.png`) | Artwork (`<name>-art.png`) |
| --- | --- | --- |
| EREB | `Erebj.png` | `Awakening Ereb 2.png` |
| UNO | `Ui character gc classic Uno 1.png` | `Uno01.png` |
| IRIS | `Ui character gc classic Iris.png` | `Iris - Arte Base copyright.png` |
| KALLIA | `Ui character gc classic Kallia 1.png` | `Kallia - Arte Base copyright.png` |
| MARI | `Ui character gc classic Mari 1.png` | `Mari0.png` |
| VEIGAS | `Ui character gc classic Veigas 1.png` | `Beigas.png` |
| AI | `Ui character gc classic Ai 1.png` | `AI - ARTE BASE.png` |
| DECANE | `Ui character gc classic Decane 1.png` | `Decane - Arte Base 2.png` |
| ELESIS | `Ui character gc classic Elesis 1.png` | `Elestance.png` |
| LIRE | `Ui character gc classic Lire 1.png` | `Lire8.png` |
| ARME | `Ui character gc classic Arme 1.png` | `Arme17.png` |
| SIEGHART | `Ui character gc classic Sieghart 1.png` | `Sieghart5.png` |
| JIN | `Ui character gc classic Jin 1.png` | `Jin stand.png` |
| LASS | `Ui character gc classic Lass 1.png` | `Las14.png` |
| DIO | `Ui character gc classic Dio 1.png` | `Dio13.png` |
| ZERO | `Ui character gc classic Zero 1.png` | `Zero8.png` |
| LUPUS | `Ui character gc classic Lupus 1.png` | `Lupus6.png` |
| HOLY | `Ui character gc classic Holy 1.png` | `Lime2.png` |
| REY | `Ui character gc classic Rey 1.png` | `Ray2.png` |
| AMY | `Ui character gc classic Amy 1.png` | `Amy6.png` |
| RONAN | `Ui character gc classic Ronan 1.png` | `Ronan8.png` |
| RYAN | `Ui character gc classic Ryan 1.png` | `Ryan10.png` |
| AZIN | `Ui character gc classic Asin 1.png` | `Asin2.png` |
| LIN | `Ui character gc classic Lin 1.png` | `Rin4.png` |
| EDEL | `Ui character gc classic Edel 1.png` | `Edel1.png` |
