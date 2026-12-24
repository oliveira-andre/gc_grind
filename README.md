# Grand Chase character tracker

A small Rails app that replaces a spreadsheet: which daily and weekly dungeons each character still
has to run, plus their power, gear, props, titles and other progress. One player, no login, meant
to be opened on the machine that runs it. Every edit saves at once.

## Run it on the Mac

Needs Ruby (see `.ruby-version`) and a local PostgreSQL.

```bash
bin/setup   # first time: installs gems, creates and seeds the database, starts the server
bin/dev     # afterwards
```

Open http://localhost:3000.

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
is no login, so anyone on the network could then change or reset your progress.

After changing the `Gemfile`, rebuild with `docker compose -f .devcontainers/docker-compose.yml build`.

Dev container tools need to be pointed at `.devcontainers/devcontainer.json`. VS Code only
auto-detects a folder named `.devcontainer` (singular).

## The two keep separate progress

The Mac run stores progress in the Mac's PostgreSQL. The container stores it in the Docker volume
`gc_grind_db_data` (listed by `docker volume ls` as `gc_grind_gc_grind_db_data`). Something ticked in one does not appear in the other. Pick one for your real
progress.

Do not run both at the same time: both use port 3000 and the same `tmp/` folder.

## Resets

Each reset applies to every character and only marks dungeons as not done. Power, gear, props,
titles and everything else stay as they are. There is no undo.

| Button       | Looks like        | Clears             |
|--------------|-------------------|--------------------|
| Reset daily  | the icon and `1d` | TOD, Calnat        |
| Reset weekly | the icon and `1w` | Ilusões, Void 1/2/3, Void 4 |
| Reset all    | the icon, in red  | all of the above   |

The icon comes from Font Awesome Free (CC BY 4.0); its licence notice travels inside
`app/views/characters/_reset_icon.html.erb`.

## Changing the lists

Dungeons, gear pieces, props, titles and tiers live in `app/models/catalog.rb`. Keys are what gets
stored, so changing a label is safe, while changing a key orphans what was stored under the old one.

- **Dungeon:** add a line to `DUNGEONS` with `:daily` or `:weekly`.
- **Prop:** add a line to `PROPS`. Every piece gets it, except pieces that list its key as one they
  do not have (the third value in `PIECES`).
- **Title:** add a line to `TITLES`.
- **Gear piece:** add a line to `PIECES`, then give the existing characters a row for it. This only
  adds missing rows and changes nothing that exists:

  ```bash
  bin/rails runner 'Character.find_each(&:create_missing_pieces!)'
  ```

## Adding a character

Add an entry at the **end** of `db/seeds/characters.yml` (the order in the file is the order on the
board), then run:

```bash
bin/rails db:seed
```

The end matters: a character's position on the board is its place in the file, and no two characters
can share one, so an entry added in the middle is refused ("Position has already been taken").

`name` and `owned` are required (`owned: []` for no gear). Keys must be spelled exactly as in
`app/models/catalog.rb`; seeding stops at a new character with an unknown one and names it. Seeding
only creates characters whose name does not exist yet; it never changes one that does, so editing an
existing entry has no effect (and renaming one is refused, because its position is taken).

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
