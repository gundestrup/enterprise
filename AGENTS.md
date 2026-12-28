# AGENTS.md

Instructions for coding agents, in the [AGENTS.md](https://agents.md/) format.
People should start with [README.md](README.md) and
[CONTRIBUTING.md](CONTRIBUTING.md). This is the only agent
instruction file: do not add `CLAUDE.md` or per-IDE rule files. Claude Code
(2.1.277 or later) reads this file when no `CLAUDE.md` exists, and one would
take its place.

## Project overview

Personal Rails app ("Enterprise") for recipes, ingredients, categories, units
and feeds, with soft delete, slugs, counter caches and an admin dashboard.

Ruby 3.4.13, Rails 8.1 (8.1 defaults), SQLite, Hotwire (Turbo and Stimulus),
Alpine.js (CSP build), Bulma, Propshaft and importmap (no Node build), Pagy,
FriendlyId, Devise. Design notes are in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Commands

```bash
bin/setup --skip-server   # install gems and prepare the database
bin/dev                   # run the server
bin/rails test            # tests, without the browser ones
bin/rails test:system     # browser tests (headless Chrome)
bin/rubocop               # Ruby style
bin/brakeman              # security scan
bin/bundler-audit check   # Ruby dependency audit
bin/importmap audit       # JavaScript dependency audit
bin/ci                    # everything above and Markdown lint
bin/install-hooks.sh      # once per clone: pre-commit and pre-push hooks
bin/rails db:dump         # copy of the database in storage/dumps/ (real data)
bin/rails db:backup       # copy in storage/backups/, made before each deploy (real data)
bin/rails 'version:bump[patch]'  # or minor, major: only for a release, when asked
```

## Testing

- Minitest with `TestFactory` (`test/test_helper.rb`). No RSpec or FactoryBot.
- Browser tests (`test/system`) click through every main action as a user would,
  and check its success or refusal message with `assert_flash`. A new button,
  link or message gets a click test. Edge cases, permissions and stored data in
  detail belong in the faster controller and model tests.
- Browser tests fail on any browser console error. They run in up to four
  browsers (`PARALLEL_WORKERS` overrides). `sign_in_as`
  skips the form; use `sign_in_through_form` only when signing in is what is
  tested.
- Controller behaviour goes in `test/controllers/<name>_controller_test.rb`;
  flows across controllers, such as permissions, go in `test/integration`.
- Assert what the user sees and what is stored. A test that only checks for a
  `200` or a redirect is not enough; `assert_redirected_with` checks the message.
- Every new action that changes data needs a row in
  `test/integration/access_control_test.rb`.
- Run `bin/rails test` and `bin/rubocop` before reporting work as done.
- Coverage is written to `coverage/index.html`.

## Code style

- RuboCop with `rubocop-rails-omakase` is the only style configuration.
- Use `params.expect`. Redirect after `PATCH` or `DELETE` with
  `status: :see_other`.
- Answer a successful action with a redirect and a flash message, and an invalid
  form with `render ..., status: :unprocessable_content`. Use a Turbo Frame for
  inline editing; add a Turbo Stream only when a redirect cannot do the job.
- Change data with a form, not a link: `button_to`, or `action_button` with
  `method:`.
- Views use Bulma classes and CSS variables (light, dark and LCARS themes), with
  no hard-coded colours. Icons are `lucide_icon` with `icon-sm` to `icon-xl`.
  Reuse `app/views/shared` and the helpers in `ApplicationHelper`.
- Alpine is the CSP build. Prefer inline expressions; put a component in
  `app/javascript/components.js` when it needs globals such as `localStorage`.
  Stimulus is for browser APIs.
- No text in a view, helper or controller: use `t`, with the English and the
  Danish text in `config/locales`. `bin/rails test` checks both languages with
  `i18n-tasks`. Put `I18n.locale` in every `cache` key, and use full keys inside
  a block given to `render layout:`. See CONTRIBUTING.md.
- Prefer what Rails and the installed gems provide over helpers, concerns or
  services of our own.

## Security

- Never commit or show `.env.local`: it holds the server's address and the secrets.
- Files in `storage/dumps/` from `db:dump` and in `storage/backups/` hold real
  users and password hashes:
  never commit, quote or send them. The same goes for `storage/original.sqlite`, the
  original program's database.
- Deploys (`bin/kamal deploy`) must never replace the production data. Deploy only
  when asked.
- There is no Pundit. Set `authenticate_user!`, `authorize_admin` or an owner
  check on every action, including `create` and `deleted`.
- A Content Security Policy is on: inline scripts need `nonce: true`, and in the
  layout they go inside `hashed_inline_scripts`, because pages cached for
  visitors (`PublicCaching`) have no nonce.

## Pitfalls

- The database is SQLite. Its `LIKE` and `LOWER` only ignore case for A to Z:
  search with `containing` (`ApplicationRecord`), which uses `unicode_lower`.
- Recipe search uses an FTS5 index kept by callbacks; run `Recipe.reindex_all`
  after writing recipes without them.
- `db/migrate/20261216081418_create_schema.rb` stands for the 78 older migrations.
  Keep its number: databases that ran those skip it.
- `SoftDeletable` overrides `destroy` and saves `deleted_at` with callbacks.
  Default scopes hide deleted records; use `unscoped` to restore or remove one.
- There are two databases: `primary` and `error_dashboard` (errors, shown at `/red`). Name
  one for a single step, as in `bin/rails db:rollback:primary`.
- No Active Job queue adapter or Action Cable broadcasting is in use. Where a
  generic skill assumes PostgreSQL, Solid Queue or Sidekiq, this file wins.

## Commits and documentation

- Commit only when asked. Recent history uses `type: summary` (`chore:`,
  `docs:`).
- Record user-visible and operational changes in [CHANGELOG.md](CHANGELOG.md), under
  Unreleased. `VERSION` changes only with a release ([steps](CONTRIBUTING.md#releases)).
- Update README, `CONTRIBUTING.md`, this file and `docs/` in the same change as
  the code.

## Skills and tools

- Project skills are in `.agents/skills/<name>/SKILL.md`: `records`,
  `recipe-search`, `pages-and-forms`, `page-caching`, `accounts`, `testing` and
  `deploy-and-data`. Read the one that fits before you start, and change it together
  with the code it describes. See [.agents/skills/README.md](.agents/skills/README.md).

## CI

`.github/workflows/ci.yml` runs Markdown lint, RuboCop, Brakeman, both
dependency audits, Semgrep, the tests and the browser tests. After the tests it sends the code
and its coverage to SonarQube Cloud (`sonar-project.properties`), and the coverage to Codecov.
`.github/workflows/release.yml` runs the same for a pushed version tag and then publishes the
release. Tag only when asked.
