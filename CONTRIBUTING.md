# Contributing

How to work on the code. Set up first with
[Installation](docs/INSTALLATION.md#development), and read
[Architecture](docs/ARCHITECTURE.md). Code style, security rules and known
pitfalls are in [AGENTS.md](AGENTS.md), for people too.

Contributions are accepted under the project's licence, [AGPL-3.0-or-later](LICENSE).

## Layout

| Path | Contents |
| ---- | -------- |
| `app/controllers` | One controller per resource; `admin/` for the dashboard, `api/` for the [API](docs/API.md) |
| `app/models` | Records; `concerns/` has soft delete and slugs |
| `app/services` | Work across models: cleanup, counters, user deletion |
| `app/views/shared` | Page header, errors, pagination, flash, navigation |
| `app/javascript` | Stimulus controllers and Alpine components |
| `lib` | Import from the original program; backups and dumps; the version |
| `test` | Minitest, see below |

## Workflow

1. Branch from `main`.
2. Change the code, its tests and its documentation together.
3. Add a line to [CHANGELOG.md](CHANGELOG.md) for what a user or operator will
   notice.
4. Run `bin/ci`.
5. Open a pull request on GitHub. Commit messages use `type: summary`, such as
   `fix:`, `feat:`, `docs:` or `chore:`.

Enable the git hooks once per clone, which run RuboCop before a commit and
`bin/ci` before a push:

```bash
bin/install-hooks.sh
```

## Releases

Versions follow [Semantic Versioning](https://semver.org/): the first number goes up when
someone who runs the site must do something by hand, the second for new features and the
third for fixes.

1. Raise the number with `patch`, `minor` or `major`. This changes `VERSION`, and moves the
   lines under Unreleased in `CHANGELOG.md` to a heading with the number and the date:

   ```bash
   bin/rails 'version:bump[patch]'
   ```

2. Commit both files as `chore: release` and the number, and push.
3. Tag that commit on `main` with `v` and the number, and push the tag:

   ```bash
   git tag v1.2.0
   ```

   ```bash
   git push origin v1.2.0
   ```

GitHub then checks that the tag, `VERSION` and the changelog agree, runs everything CI
checks and publishes the release (`.github/workflows/release.yml`). Its notes are the
changelog of that version. If a check fails, nothing is published: delete the tag, fix the
problem and tag again. A release does not deploy anything.

`bin/rails version:show` shows the current number.

## Tests

```bash
bin/rails test                                   # models, controllers, flows
bin/rails test test/models/unit_test.rb          # one file
bin/rails test:system                            # browser tests
bin/ci                                           # everything CI checks
```

| Folder | For |
| ------ | --- |
| `test/models`, `test/services`, `test/jobs` | Rules without a request |
| `test/controllers` | What an action shows and stores |
| `test/integration` | Permissions, sign-in and other flows |
| `test/system` | Clicking through the app in headless Chrome |

- Create data with `TestFactory` (`test/test_helper.rb`), not fixtures.
- Every action that changes data needs a row in
  `test/integration/access_control_test.rb`.
- A new button, link or message gets a click test that checks the message with
  `assert_flash`.
- The browser tests use up to four browsers; set `PARALLEL_WORKERS=1` to follow
  one. Selenium downloads a matching Chrome driver on first use. For your own
  Chromium set `CHROME_BIN` and `SE_CHROMEDRIVER`.
- Coverage is written to `coverage/index.html`. CI also sends it to
  [SonarQube Cloud](https://sonarcloud.io/project/overview?id=gundestrup_enterprise) and
  [Codecov](https://codecov.io/gh/gundestrup/enterprise).

## Translations

The site is in English (`en`, the default) and Danish (`da`). No text is written
in a view, helper or controller: use `t(".key")` in views, so that
`recipes/_form.html.erb` finds `recipes.form.key`, and a full key elsewhere.
The texts are in `config/locales/`: `app.en.yml` and `app.da.yml` for the
application, `flash_messages.*.yml` for the success and refusal messages,
`models.*.yml` for the names of records and fields. Devise, dates, numbers and
validation messages come from the `devise-i18n` and `rails-i18n` gems, and
Pagy has its own Danish file.

- Add every new text to **both** languages. `test/i18n_test.rb` (run by
  `bin/rails test` and `bin/ci`) fails on a missing, unused or inconsistent
  key, or on files that are not sorted; `bundle exec i18n-tasks missing` and
  `unused` show which, and `bundle exec i18n-tasks normalize` sorts the files
  (keys stay in `app`, `models`, `flash_messages` and `devise`, as set in
  `config/i18n-tasks.yml`). The English text is what the tests read.
- A block given to `render layout:` (such as `shared/page_header`) is looked up
  as the layout, so use the full key in it.
- A cached fragment (`cache`) must have `I18n.locale` in its key.
- To add a language, add it to `locales` in `config/i18n-tasks.yml` (a test checks
  this) and to `config.i18n.available_locales` in
  `config/application.rb`, add its files for the application and the models,
  add it to every entry in `db/seeds.yml`, and add it to the Cloudflare rule in
  `docs/CACHING.md`.

## Continuous integration

`.github/workflows/ci.yml` runs Markdown lint, RuboCop, Brakeman, the importmap
and gem audits, the tests and the browser tests. `bin/ci` runs the same checks
locally (`config/ci.rb`), plus setup.

## Changing dependencies

See [Dependencies](docs/DEPENDENCIES.md#adding-and-updating).
