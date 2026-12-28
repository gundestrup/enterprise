---
name: deploy-and-data
description: Deploy this app with Kamal and handle its data safely - deploy, rollback, backups, restore, database dumps, maintenance tasks, production settings and the Docker image. Use when deploying or rolling back, copying, restoring, importing or sharing the database, running a task or console on the server, changing config/deploy.yml, .kamal, the Dockerfile, production.rb or an environment variable, or updating gems and Ruby.
---

# Deploy and data

The steps are in [Installation](../../../docs/INSTALLATION.md#kamal); follow them, and do
not make up commands. This page says what to be careful with.

## Ask the user first

| Command | Why |
| ------- | --- |
| `bin/kamal deploy`, `setup`, `redeploy`, `rollback` | Changes the live site. Only when asked |
| `bin/kamal app stop`, `remove`, `proxy reboot` | Takes the site down |
| `bin/kamal app exec`, `console`, `cleanup`, `server exec` | Works on real data |
| Anything that writes to the `enterprise_storage` volume | Holds the only live database |
| Deleting from `storage/` | `dumps/` and `backups/` hold real data |

The production data is made in production. Nothing on this machine may replace it.

Do not show the output of `bin/kamal config` or `bin/kamal secrets`: it can hold
secrets. Never print `.env.local`.

## Before a deploy

1. `git status` is clean: Kamal builds the last commit, not your changes.
2. `bin/ci` passes.
3. Each new migration also works while the old version still runs. Remove a column one
   deploy later.
4. A new environment variable is in `config/deploy.yml`: under `env.clear`, or under
   `env.secret` **and** in `.kamal/secrets`. Also in `.env.example`, the list in
   `config/boot.rb` (empty means not set) and the table in `docs/INSTALLATION.md`.
5. `CHANGELOG.md` has the deploy notes.

`.kamal/hooks/pre-deploy` then backs up the database on the server. If that fails, the
deploy stops and the old version stays up. Do not go around it.

A rollback brings back the code, not the data. To restore the data, follow
[Restore with Kamal](../../../docs/INSTALLATION.md#restore-with-kamal) one step at a time.

## Settings that belong together

- **One server and one Puma process.** SQLite is a file, and the page cache is in the
  memory of the process.
- The containers, image and volume are named after `SERVICE` in `.env.local` (`enterprise`
  by default), in `config/deploy.yml` and `.kamal/hooks/pre-deploy`.
- `APP_HOST` is the name in e-mailed links and the only host the app answers to. Others
  go in `ALLOWED_HOSTS`. A wrong one gives a bare `403`, though `/up` still answers.
- A new secret goes in four places: `.env.example`, `config/boot.rb`, `config/deploy.yml` and
  `.kamal/secrets`.
- The Ruby version is in `.ruby-version`, `Gemfile`, `Dockerfile` and the CI workflow.

## Copies of the database

| Task | Result | May be shared |
| ---- | ------ | ------------- |
| `db:dump` | `storage/dumps/`, real users and password hashes | **No** |
| `db:backup` | `storage/backups/`, the newest 20 | **No** |

- Do not copy a `.sqlite3` file while the app runs: recent changes are in the `-wal` file.
  Use `db:dump`, or `.backup` in the `sqlite3` command.
- `.dockerignore` must keep `storage/`, `.env*` and the keys out of the image.
- `db:import_original` (`IMPORT_FILE` in `.env.local`) fills an empty database from a SQLite copy of the
  original program's; `DRY_RUN=1` saves nothing. The file holds real users: never commit it.

## After changing data by hand

```bash
bin/rails maintenance:update_counters
```

```bash
bin/rails runner Recipe.reindex_all
```

`maintenance:cleanup_old_deletions` removes records deleted more than 30 days ago,
accounts not confirmed within 31 days and errors not seen for 90 days, **for good**. `maintenance:regenerate_slugs:all` changes the public address of every record
whose slug does not follow its name ([records](../records/SKILL.md#slugs)).

## Updating gems

Follow [Adding and updating](../../../docs/DEPENDENCIES.md#adding-and-updating), one gem
at a time, and read its changelog. These need extra care:

| Gem | Check |
| --- | ----- |
| `activerecord-searchable` | `config/initializers/searchable.rb` replaces a method in it |
| `sqlite3`, `rails` | `config/initializers/sqlite_unicode.rb` replaces methods of the adapter |
| `capybara`, `selenium-webdriver` | The Chrome fix in `test/application_system_test_case.rb` |
| `devise-i18n`, `rails-i18n` | Texts and e-mails in both languages |
| `lucide-rails` | An icon that was renamed raises an error when the page is shown |
