# Grand Chase character tracker

A small Rails app that replaces a spreadsheet: which daily and weekly dungeons each character still
has to run, plus their power, gear, props, titles and other progress. Each player has a profile,
opened with a username and no password; the app is meant to be opened on the machine that runs it.
Every edit saves at once.

## Run it on the Mac

Needs Ruby (see `.ruby-version`) and a local PostgreSQL.

```bash
bin/setup   # first time: installs gems, creates and seeds the database, starts the server
bin/dev     # afterwards
```

Open http://localhost:3000.

## Profiles

The first screen asks whose progress to open.

- **Log in:** type the username of a profile. Capitals do not matter. The browser stays logged in
  until the profile is switched.
- **New profile:** type a username that is free. The profile starts with every character of the game
  and nothing done yet, and is logged in.
- **Switch:** the button with the profile's name at the end of the board's top bar leads back to the
  first screen.

Each profile has its own characters, order, ticks, power, gear and props, and a reset clears only the
dungeons of the profile that is logged in. A character of one profile cannot be opened or changed
from another.

Usernames are stored in lower case, are unique, and are made of letters, numbers, dots, dashes and
underscores, at most 30. The database enforces the lower case and the uniqueness itself.

There are no passwords, by choice: whoever can reach the app can open any profile by typing its
name. Profiles keep players apart; they do not protect one from another.

The progress that came from the sheet is the profile `b1gb0ss`. To give a profile another name:

```bash
bin/rails runner 'Profile.named("b1gb0ss").update!(username: "another-name")'
```

(The seed file would then make a new `b1gb0ss` on its next run; change the name in `db/seeds.rb` too.)

## Run it in the container

Needs Docker with Compose.

```bash
docker compose -f .devcontainers/docker-compose.yml up
```

The first start builds the image, which takes a while. Every start prepares the database, so there
is nothing else to run. Open http://localhost:3000. Stop it with:

```bash
docker compose -f .devcontainers/docker-compose.yml down
rm -f tmp/pids/server.pid
```

The `rm` is for the Mac: the repository is shared with the container, and a pid file it leaves
behind can make `bin/dev` refuse to start with "A server is already running".

The app and the Selenium port are reachable from this machine only; for LAN access to the app,
remove `127.0.0.1:` from the `web` port in `.devcontainers/docker-compose.yml`, knowing that there
are no passwords, so anyone on the network could then open any profile and change or reset its
progress.

After changing the `Gemfile`, rebuild with `docker compose -f .devcontainers/docker-compose.yml build`.

Dev container tools need to be pointed at `.devcontainers/devcontainer.json`. VS Code only
auto-detects a folder named `.devcontainer` (singular).

## The two keep separate progress

The Mac run stores progress in the Mac's PostgreSQL. The container stores it in the Docker volume
`gc_grind_db_data` (listed by `docker volume ls` as `gc_grind_gc_grind_db_data`). Something ticked in one does not appear in the other. Pick one for your real
progress.

Do not run both at the same time: both use port 3000 and the same `tmp/` folder.

## On a phone

Both screens are laid out for a phone: one column, nothing scrolls sideways (the gear grid scrolls
inside its own box), and everything to tap is at least 44px tall. The browser tests check this at
390px and 320px wide.

The server only answers on this machine. To open the app from a phone on the same Wi-Fi, start it
with `bin/rails server -b 0.0.0.0` and open `http://<this Mac's IP address>:3000` on the phone. There
are no passwords, so anyone on that network could then open any profile and change or reset its
progress. The phone's browser
has to be a recent one (`allow_browser versions: :modern` turns older ones away).

## The look

`DESIGN.md` is the design reference: a dark canvas ruled into cells by hairlines, white headlines,
small mono labels, and violet as the only colour. Its tokens are the variables at the top of
`app/assets/stylesheets/application.css`. Where it is silent the app adds its own, marked there:
the bright violet used for "done" (the reference only describes a violet texture), a red for errors
and Reset all, and 44px controls on touch screens instead of its 38px.

The fonts in `app/assets/fonts` are the open faces the reference names: Inter and Inter Tight
(© The Inter Project Authors) and JetBrains Mono (© The JetBrains Mono Project Authors), each under
the SIL Open Font License 1.1 (<https://openfontlicense.org>). They are the Latin variable files
from Fontsource, served by the app itself, so nothing is fetched from another site.

## The icon

`app/assets/images/icon.png` is the app's icon. `bin/icons` (it needs ImageMagick) cuts it into the
files in `public/` that the layout and `/manifest.json` name:

| File | Shown |
| --- | --- |
| `favicon.ico`, `icon-192.png` | in a browser tab, on a bookmark, in a list of sites |
| `apple-touch-icon.png` | on an iPhone's home screen (Share, then Add to Home Screen) |
| `icon-192.png`, `icon-512.png`, `icon-maskable-512.png` | where Android or a computer installs the app |
| `icon-maskable-512.png` | beside a link to the app sent in a messaging app |

To change the icon, replace the picture and run `bin/icons` again. It cuts the empty margin off, so
any square picture with a see-through background will do. The first two kinds stay see-through
around the drawing. The others put it on the canvas colour with room around it: an iPhone paints
black whatever is see-through, and Android cuts a shape of its own out of the middle.

A phone keeps the icon it was given: after a change, take the app off the home screen and add it
again. Messages fetches a page to preview a link under the name of a very old Safari, so
`ApplicationController` lets link previews past `allow_browser`.

## Character pictures

A character can have two pictures, both files in `app/assets/images/characters`:

| File | Shown |
| --- | --- |
| `<name>-icon.png` | small, beside the name on its card |
| `<name>-art.png` | large, in the first cell of its page |

`<name>` is the character's name as in a web address: lower case, anything but letters and digits
turned into a hyphen (`AI` is `ai-icon.png`). A character with no such file is shown without a
picture, so a new character needs none. Any shape of artwork fits: it is drawn whole inside its
cell and never makes the row taller.

The app serves the files itself, so nothing is fetched from another site. They are lazy: the browser
fetches a picture only when it is about to be seen and never waits for one to show the page. Their
addresses carry a fingerprint of the file, so the browser keeps them for good and fetches again only
when a file changes.

The 50 pictures in the app are the ones on the Grand Chase wiki, saved on 2026-12-26: the icon and
the artwork of each character on <https://grandchase.fandom.com/pt-br/wiki/Personagens>, and Ereb's
from <https://grandchase.fandom.com/wiki/Ereb>. The design document lists the wiki file behind each
one. They are as the wiki served them, with two exceptions for Ereb: his artwork is the wiki's own
800px rendering (the original is 4000px and 6.5 MB), and his icon has its empty margin cut off so
that it fills its box like the others. They are KOG's game art, fine for a private tracker; think
again before publishing this repository with them in it.

The wiki's image host turns automated downloads away, so new pictures have to be saved from a
browser.

## Narrowing the board

The search box takes any part of a name. Under the summary is a row of chips, "Still to do": Any
dungeon, then one for each dungeon. They are buttons that stay pressed, and nothing they do is saved.

- A dungeon's chip leaves the characters that still have that dungeon to do.
- With several chips pressed, a character stays if it has any of those dungeons left.
- Any dungeon leaves everyone with something left. It and the dungeons' own chips take each other's
  place.
- With no chip pressed, every character is on the board. The chips combine with the search.

Ticking a dungeon on a card never makes that card go away under the pointer: it leaves the next time
a chip or the search is used. The chips come from the list of dungeons, so a new dungeon gets one.

## Ticking for several characters

Under the chips is a line, "Tick for several". It opens to every character by name and, below them,
the dungeons.

1. Press the characters you played. They do not have to be near each other on the board.
2. Press a dungeon: it is ticked for all of them at once, on their cards too.

A dungeon's box is ticked when everyone chosen has done it and shows a dash when only some have.
Pressing it ticks it for all of them; pressing a ticked one unticks it for all of them. "Select all"
chooses every character on the board, whatever the search or the chips hide, and "Clear" lets go of
everyone. Who is chosen is not saved: a reload starts with nobody.

It is one request, and all or nothing: either every chosen character is marked or none is.

## Importing the spreadsheet

The button with the arrow beside the search leads to the import. It brings what the sheet says into
the board of the profile that is logged in, so nothing has to be ticked by hand.

1. In Google Sheets: File > Download > Microsoft Excel (.xlsx). One file holds every tab.
2. Choose that file and press "Read the file". Nothing is saved yet.
3. The next page says what would change, character by character, and names every cell it could not
   read. "Apply these changes" asks once more, then makes all of them or none.

There is no undo, so [back up](#backing-up) before a big import. Importing the same file again
changes nothing.

What is read, from the tab with the headings CHAR, BRINCO/PIERCING, ELMO and so on, and the tab with
Personagem and Peça:

| In the sheet | Becomes |
|---|---|
| The column before the headings (`>1300K`) | Power |
| BRINCO/PIERCING | The Brinco/Piercing grade, as it is. With Épicos, Dimensional or Caos the character has Brinco and Piercing; with Falta or Em progresso not yet |
| ANEL, COLAR, TORNOZELEIRA, DIADEMA … CAPA | Has the piece: OK, a name or a number is yes; FALTA or X is no |
| Frag Infinito, QUANTIDADE | Frag Infinito |
| TITULO: RENAK, VAZIO 1 | Títulos: OK is yes; FALTA or X is no |
| CRISTAIS: MISSÕES | Missões: OK is yes; FALTA or X is no |
| The props tab, TRUE or FALSE | The props of each piece |

An empty cell changes nothing. What the sheet has no column for stays as it is: the other títulos,
the Infinito ticks, and MP while the piece has room for it. Not
read at all: the dungeon columns (those ticks are made in the app), CORE, ATK+AS, Frag Caos,
DESMACHE, the numbers under each piece and the names of Anel and Colar.

Tabs and columns are found by their headings, so a tab can be renamed and a column moved, and
hidden tabs are passed over. Characters are matched by name (Lime, Rufus and Ley are Holy, Lupus and
Rey); one that is not on the board is skipped and said so.

The file is only read: it is not kept, and the app never contacts Google. Since anyone who can
reach the app can upload a file, what a file may be is bounded: 2 MB, and limits on what it unpacks
to, on its tabs, cells and characters.

## Resets

Each reset applies to every character of the profile that is logged in, and to no other profile. It
only marks dungeons as not done. Power, gear, props,
titles and everything else stay as they are. There is no undo.

| Button       | Looks like        | Clears             |
|--------------|-------------------|--------------------|
| Reset daily  | the icon and `1d` | TOD, Calnat        |
| Reset weekly | the icon and `1w` | Abissal, Ilusões, Void 1/2/3, Void 4 |
| Reset all    | the icon, in red  | all of the above   |

The icon comes from Font Awesome Free (CC BY 4.0); its licence notice travels inside
`app/views/characters/_reset_icon.html.erb`.

## Gear and props

A character has 17 pieces. Fifteen of them take props. Colar and Tornozeleira do not: a character
has them or not, and that is all.

There are six props: Acerto Crítico, Dano Crítico, Ataque, Ataque Especial, Back Attack and MP. A
piece holds five of them. Anel, Brinco and Piercing have no Back Attack and hold four of the other
five. A piece with every slot taken is at 100%, whichever props took them, so MP in the place of
another prop costs nothing and a character's props are counted out of 72 (12 x 5 + 3 x 4).

The app refuses one prop more than a piece holds. On a full piece the box of the prop left over is
faded and does not answer: untick another prop first, then tick it.

## Changing the lists

Dungeons, gear pieces, props, titles and tiers live in `app/models/catalog.rb`. Keys are what gets
stored, so changing a label is safe, while changing a key orphans what was stored under the old one.

- **Dungeon:** add a line to `DUNGEONS` with `:daily` or `:weekly`.
- **Prop:** add a line to `PROPS`. Every piece that takes props gets it as one more to choose from,
  except pieces that list its key as one they do not have (the fourth value in `PIECES`). How many
  props a piece holds does not change: that is the third value in `PIECES`.
- **Title:** add a line to `TITLES`.
- **Gear piece:** add a line to `PIECES` with how many props it holds (0 for a piece that is only had
  or not), then give the existing characters a row for it. This only adds missing rows and changes
  nothing that exists:

  ```bash
  bin/rails runner 'Character.find_each(&:create_missing_pieces!)'
  ```

## The order of the board

The cards are in the order of the wiki's character list, which is the order the characters came to
the game in, with Ereb (the newest) last. To change it, drag a card by the handle beside its power
(the two arrows), with a mouse or a finger, and drop it where it should go. With the keyboard, put
the focus on the handle and press an arrow key: left or up for one place earlier, right or down for
one place later. The new order is saved at once, and the previous and next links on a character's
page follow it. If a move cannot be saved the card goes back and the "Could not save" banner shows.

While the search or a "Still to do" chip narrows the board, a card moves past the hidden cards; they
keep their own places.

The button beside the search (three staggered bars, "Back to the initial order") puts every card back
where a new board has it. It asks first, "Are you sure you wanna reorder all positions?", because the
order you made is not kept anywhere else. It changes nothing but the places, and only on your board.
From a console the same is `Profile.named("b1gb0ss").restore_initial_order!`.

The order is the `position` column, kept by the `acts_as_list` gem. The dragging is SortableJS (MIT),
a copy of which is in `vendor/javascript`. The icons of the handle and of the button back to the
initial order come from Font Awesome Free (CC BY 4.0), like the one on the reset buttons.

## Adding a character

The characters of the game are the list `CHARACTERS` in `app/models/catalog.rb`; a new profile starts
with all of them. When the game gets a new one, add its name at the end of that list and run:

```bash
bin/rails runner 'Profile.find_each(&:add_missing_characters!)'
```

Every profile then has it, at the end of its board and with nothing done; each player drags it to
the place they want. To give it pictures, add the two files described under "Character pictures".

`db/seeds/characters.yml` is something else: the progress the sheet had, which `bin/rails db:seed`
gives to the profile `b1gb0ss` (making the profile if it is missing). Seeding only creates characters
that profile does not have yet; it never changes one it has and never touches another profile, so
editing an existing entry has no effect. In an entry, `name` and `owned` are required (`owned: []` for
no gear), and keys must be spelled exactly as in `app/models/catalog.rb`: seeding stops at a new
character with an unknown one and names it.

In the container, prefix the commands above with
`docker compose -f .devcontainers/docker-compose.yml exec web`.

## Tests

```bash
bin/rails test:all   # everything, system tests included (needs Chrome)
bin/ci               # setup, style, security audits, tests without the system ones, seed check
```

`bin/ci` currently ends red: its Brakeman step fails on a warning about the Ruby version, which is
still to be decided on.

In the container (with the stack up), first create the test database, once per new volume. Starting
the stack creates only the development one, and the test run does not create a missing database.

```bash
docker compose -f .devcontainers/docker-compose.yml exec -e RAILS_ENV=test web bin/rails db:prepare
```

Then run the tests:

```bash
docker compose -f .devcontainers/docker-compose.yml exec web bin/rails test:all
```

There the browser runs in the `selenium` service. It allows 5 browser sessions at once, so the
compose file caps the test workers at 5 (`PARALLEL_WORKERS`). Raise both together.

`bin/rails test` always runs in the test environment, against the test database, so it does not
touch your progress. The test helper also refuses to run in any other environment, or against a
database whose name does not start with `gc_grind_test`.

## Backing up

The database is the only copy of your progress. To save a copy of it by hand, on the Mac:

```bash
pg_dump gc_grind_development > ~/gc_grind_backup.sql
```

For the container's database, with the stack up:

```bash
docker compose -f .devcontainers/docker-compose.yml exec -T db pg_dump -U postgres gc_grind_development > ~/gc_grind_backup.sql
```

## Commands that erase progress

Any `db:` task other than `db:prepare`, `db:migrate` and `db:seed` can erase progress. Do not run
these on real data:

```bash
bin/rails db:reset
bin/rails db:drop
bin/rails db:setup
bin/rails db:schema:load
bin/rails db:purge
bin/rails db:rollback          # there is one migration, so undoing it drops every table
bin/rails db:migrate:redo      # the same
bin/rails db:migrate:reset
bin/rails db:seed:replant
bin/setup --reset
docker compose -f .devcontainers/docker-compose.yml down -v   # deletes the container's database
```
