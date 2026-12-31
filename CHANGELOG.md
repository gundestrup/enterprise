# Changelog

Notable changes to this project, following
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
[Semantic Versioning](https://semver.org/). The current version is in [VERSION](VERSION).

## [Unreleased]

## [1.6.0] - 2026-12-31

### Added

- A recipe search that finds nothing offers "Did you mean" with the nearest spelling that
  does find something.
- Both ingredient boxes, in import and in find by ingredients, suggest names that are spelled
  nearly like what you typed. They are only suggested, never chosen for you.
- **Find by ingredients** on the recipes page: mark ingredients as must have, nice to have or
  must not contain, and see the recipes that match best first, with what else they need.
  Open to visitors. An administrator can mark basics, such as salt and water, that are not
  counted as missing.
- Recipes can say how many servings they are for. On the recipe page you can change the
  number to see the amounts for more or fewer; the recipe itself is not changed. Import
  fills the number in when the recipe states it. The API has it as `servings`.

### Fixed

- When an import cannot be saved, the check page marks the lines and fields to correct, opens
  at the first one and gives the line number. A missing unit or quantity is said once, not twice.

### Deploy notes

- Two migrations add `servings` to recipes and `basic` to ingredients. Ingredients called
  salt, vand, is, water or ice are marked basic; change that on the ingredient's edit page.

## [1.5.0] - 2026-12-31

### Added

- Import a recipe by pasting its text, in Danish or English: **Import** on the recipes page.
  You check what was read before anything is saved. For an ingredient that is not recognised
  you search the existing ones, or add it as new. You can also give a
  link to the recipe, or paste the source of its page.
- Ingredients that users add wait for an administrator's approval: **Waiting for approval**
  on the ingredients page.

### Deploy notes

- A migration adds `approved` to ingredients; those already there are approved.
- The server now fetches the pages that users give links to, so it needs to reach public
  websites over HTTP and HTTPS. It refuses internal addresses.

## [1.4.0] - 2026-12-29

### Added

- The search page shows results while you type.

### Changed

- The footer's source code link now shows the Borg Collective logo and name next to the
  GitHub icon.

### Fixed

- The error dashboard records the deployed commit with each error.

## [1.3.1] - 2026-12-29

### Fixed

- The error dashboard no longer keeps an e-mail address that is part of an error's text, such
  as a mail server's answer.

## [1.3.0] - 2026-12-28

### Added

- An API that lets other programs read recipes, categories, ingredients and units
  ([how](docs/API.md)). Administrators make and revoke its keys from the dashboard. Each key
  belongs to a user, can have an end date and is only stored as a fingerprint.
- An error dashboard at `/red` for administrators, from
  [rails_error_dashboard](https://github.com/AnjanJ/rails_error_dashboard): what went wrong,
  where in the code and how often ([how](docs/INSTALLATION.md#errors)). Errors are kept in a
  database file of their own, `storage/production_errors.sqlite3`, which the new version makes
  when it starts. The cleanup removes those not seen for 90 days.
- `/health` for a monitor: tries the database, cache and storage, and answers 503 when one
  fails. Only with the key in `HEALTH_CHECK_API_KEY`
  ([how](docs/INSTALLATION.md#health-checks)).
- An e-mail to the user when the password or the e-mail address of the account changes.
- A limit on password, confirmation and unlock e-mails: 10 a day from one address and 100 a
  day in all.
- A health check in the Docker image, so `docker ps` shows whether the app answers.
- A `Permissions-Policy` header, which tells browsers that the site never uses the camera,
  microphone, location, payment or USB.

### Changed

- A new password must have at least 12 characters, and at most 72 bytes, because the rest was
  silently ignored. Existing passwords keep working.
- In production a Turnstile answer only counts when it is for the site's own sign-up form and
  domain.

## [1.2.0] - 2026-12-28

### Added

- Cloudflare Turnstile on the sign-up form, on only when `TURNSTILE_SITE_KEY` and
  `TURNSTILE_SECRET_KEY` are set ([steps](docs/INSTALLATION.md#cloudflare-turnstile)).
- A hidden field on the sign-up form that catches programs, and limits of 5 sign-ups an hour
  from one address and 100 a day in all.
- The cleanup removes accounts that were not confirmed within 31 days. Administrators,
  disabled accounts and anyone with recipes are kept.
- `users.disabled_at`: a disabled account cannot sign in, not even after confirming its
  address again. The migration, which runs when the new version starts, disables the accounts
  that were never confirmed and are older than 31 days. The import from the original program
  disables the accounts that were disabled there.

### Changed

- The dashboard button "Cleanup Old Softdeletions" is now "Clean Up Old Records".

## [1.1.0] - 2026-12-28

### Added

- `bin/rails 'version:bump[patch]'` (or `minor`, `major`) raises the version and dates the
  changelog. Pushing the tag of the version publishes a GitHub release when all checks pass.

### Changed

- Moving from the original program needs no MySQL connection: copy its database to a SQLite
  file with DBeaver, then run `bin/rails db:import_original`
  ([steps](docs/INSTALLATION.md#moving-from-mysql)). `IMPORT_FILE` in `.env.local` names the file.
- The import adds old amounts that do not fit one line and one number, such as "1-2" or the
  same ingredient in two units, to the recipe's text. A second unit was dropped before.

### Removed

- `bin/rails db:dump_anonymized`. Development data now comes from the original program's file
  ([steps](docs/INSTALLATION.md#development)); `db:dump` and `db:backup` stay.
- `bin/rails db:import_mysql`, with the `mysql2` gem, and with it the import from a MySQL
  database that has today's tables. Version 1.0.0 still has it.

## [1.0.0] - 2026-12-27

The first release of the rebuilt Enterprise, on Rails 8.1 and SQLite. The original Rails 2
program is on the [`legacy`](https://github.com/gundestrup/enterprise/tree/legacy) branch,
and its data can be [moved over](docs/INSTALLATION.md#moving-from-mysql).

### Deploy notes

- **The database is now SQLite.** Copy the data from MySQL
  with `bin/rails db:import_mysql` (see "Moving from MySQL" in `docs/INSTALLATION.md`), and run
  `bin/rails maintenance:update_counters`.
- Keep `storage/` on a persistent volume and back it up.
- Run `bin/rails assets:precompile` in the deploy; assets are no longer built at
  boot.
- All production settings are in `.env.local`, for Kamal, Docker (`--env-file`) and
  without Docker; copy `.env.example`.
- Set `SECRET_KEY_BASE`. The app no longer has encrypted
  credentials or a `master.key`.
- Set `APP_HOST`, and `FORCE_SSL=true` when served over HTTPS.
- Set `SMTP_ADDRESS` (with `SMTP_PORT`, `SMTP_USERNAME` and `SMTP_PASSWORD` as
  needed) and `DEFAULT_FROM_EMAIL`, or e-mail may not arrive.
- A feed whose link is not a plain `http` or `https` address can no longer be
  saved until the link is corrected.

### Added

- **English and Danish.** The site follows the browser's language
  (`Accept-Language`), English by default. Texts are in `config/locales`;
  `i18n-tasks` checks both languages in the tests. Devise e-mails use the
  `devise-i18n` texts (the copies in `app/views/devise/mailer` are removed).
  Responses now send `Vary: Accept-Language`, and the Cloudflare rule in
  `docs/CACHING.md` keeps Danish visitors out of the shared cache.
- **Language switch.** A menu with the current language and its flag offers the
  other one. The choice is kept in a `locale` cookie and, for a signed in user, in
  the new `users.locale` column (run `bin/rails db:migrate`); it wins over the
  browser; a request with that cookie is not cached publicly, and the proxy
  rules in `docs/CACHING.md` bypass the cache for it.
- Deployment with Kamal (`config/deploy.yml`, settings in `.env.local`). It backs up
  the database with the new `bin/rails db:backup` before each deploy. Restoring is
  described in `docs/INSTALLATION.md`.
- The Docker image uses jemalloc and holds ready-made Brotli and gzip copies of the
  CSS and JavaScript.
- CI: tests, Markdown lint, RuboCop, Brakeman, importmap and gem audits.
- The mail server is set with environment variables. Port 465 works too, as
  Cloudflare Email Service needs; the steps are in `docs/INSTALLATION.md`.
- The cleanup of old deleted records also updates the statistics SQLite uses to
  choose indexes.
- `bin/rails db:import_mysql` to move data from MySQL, also straight from the
  database of the original program.
- Full-text recipe search with SQLite FTS5 (`activerecord-searchable`): every
  word must match, in the name, description or ingredients; name matches come first, and HTML in descriptions is ignored.
- Browser tests (`bin/rails test:system`) with Capybara and Selenium, also in CI.
- The recipe form and page both call the `fe` field "Fat energy".
- Page titles in the browser tab, a `/sitemap.xml` and a web app manifest.
- The rich text editor is loaded only on pages that have one.
- `bin/rails db:set_password` to give an imported account a password.
- `AGENTS.md`, `CHANGELOG.md`, `docs/ARCHITECTURE.md` and project skills for coding
  agents in `.agents/skills`.
- A Content Security Policy.
- A limit on repeated attempts: 10 in 3 minutes from one address for sign-in, sign-up and
  each account e-mail. The proxy must pass the visitor's address (see
  `docs/INSTALLATION.md`).
- A limit on uploads in descriptions: only JPEG, PNG, WebP and GIF pictures of at most
  10 MB each. `MAX_UPLOAD_MB` in `.env.local` sets another size. The editor says so, and
  the server refuses anything else.
- A new, empty database gets categories, ingredients and units, in English or Danish.
  `SEED_LANGUAGE` in `.env.local` chooses (`en`, `da` or `none`; English by default). A
  database that has records is never changed. Set `none` before `db:prepare` when you
  import from MySQL.
- A name field on the sign-up and account pages.
- Links from before a rename lead to the new address, for recipes, categories,
  ingredients and units.
- The `LICENSE` file: AGPL-3.0-or-later.
- Public pages can be cached by the reverse proxy: for a visitor without a session the list and show pages of recipes, categories, ingredients and units send no cookie, token or nonce and `Cache-Control: max-age=0, public, s-maxage=60`. See `docs/CACHING.md`.
- `bin/rails db:dump` copies the database to `storage/dumps/`; `db:dump_anonymized` does the same without personal data: the users become Test Admin, Test User 2 and so on, with random addresses.
- `docs/CACHING.md` has Cache Rules for Cloudflare's free plan, with two points to test first.
- The recipe, category and ingredient lists cache the part everybody sees in a 64 MB memory store: about five times as many pages a second in a local test. Edit buttons and tokens are never cached.
- The install guide shows how to run the container behind Caddy.
- With `APP_HOST` set, the app answers only to that name and the names in `ALLOWED_HOSTS` (except for `/up`); other names get a `403`.
- A comparison of Puma, Itsi, Iodine and Falcon in `docs/ARCHITECTURE.md`; Puma stays, with install size, CPU use, connection limits, the cause of Itsi's 503 errors, tuning results and a fiber-mode test.
- The Docker commands in `docs/INSTALLATION.md` were tried by hand and work. CI does not build the image.
- Tooltips on the buttons that show only an icon.
- The last administrator can no longer remove their own admin rights or close
  their account.
- Closing an account that still has recipes now says so, instead of reporting
  success and keeping the account.
- Deleted units can be removed for good, like the other deleted records.
- Restoring a recipe whose category or ingredient had been deleted no longer
  breaks the pages that show it; they are restored with it.
- **New User** on the user list creates the account and e-mails a link to choose
  a password, instead of answering that you are already signed in.
- A profile no longer links to deleted recipes, which answered "not found".
- An empty search opens on the recipes tab.
- Tests for permissions, sign-in and sign-up, inline forms, feeds, user
  deletion and cleanup.

### Changed

- Interface moved from Tailwind and Flowbite to Bulma, with Turbo, Stimulus and
  Alpine.js.
- The menu bar marks the user menu as active on the profile, account, feeds, users and
  admin dashboard pages.
- Framework defaults raised to Rails 8.1, and `params.expect`.
- Successful actions redirect with a flash message instead of rendering Turbo
  Stream templates; invalid forms answer `422 Unprocessable Content`, and only
  invalid inline forms use a Turbo Stream.
- Delete and restore return to the list they came from, keeping the page and
  search. A page left empty shows the last page.
- Delete, restore, reorder and admin role buttons are forms (`button_to`)
  instead of links with `data-turbo-method`.
- The dashboard maintenance buttons run in the app instead of starting
  `bin/rails` subprocesses.
- MySQL replaced by SQLite. Searches and uniqueness checks ignore case for every
  letter, including æ, ø and å, and all characters, emoji included, can be saved.
- MyISAM tables converted to InnoDB (needed before the move to SQLite).
- Action Cable uses the `async` adapter; nothing broadcasts, so Redis is not
  needed.
- Ruby 3.4.13, also in the `Dockerfile` (which had built on 3.2.7).
- Rails 8.1.4.1, Puma 8.2.1, Brakeman 8.1.1 and other gem updates.
- Tests are organised by controller, model and user flow, and check what the
  user sees and what is stored instead of only the response status.
- README, architecture notes and agent instructions rewritten. New usage,
  installation, contributing and dependency guides.

### Removed

- The 78 old migrations: one that creates the whole schema takes their place. A
  database that ran them needs nothing.
- The unused tables `pages`, `permissions`, `roles` and `sessions`.
- The unused gems `whenever` (with `config/schedule.rb`) and `tzinfo-data`, and the
  limit that held `json` below 3.
- Unused gems: `standard`, `rubocop-capybara`, `annotaterb`, `listen` and
  `foreman`.
- Unused binstubs, helpers, methods, scopes, routes, rake tasks and comment
  dumps.
- `/categories/<name>/recipes`, which nothing linked to: it listed the recipes of every
  category.
- The custom record cache (`Cacheable`), the recipe search service and custom
  Alpine components that inline expressions replace.
- JSON templates that could not render without `jbuilder`, and the feed page
  that had no route.
- The ingredient controller notes, which described code that no longer exists.
- Empty test boilerplate and unused fixtures.

### Fixed

- Danish: some texts were in English: the footer of the cleanup e-mails, the names of some
  fields in error messages, the heading of the new recipe page, part of the account page's
  heading and the name field for a new user. The error pages (404, 500 and so on) show both
  languages.
- A reserved name such as "New" now gives "Name is reserved" instead of "Friendly is
  reserved".
- In development, links in e-mails are written whole to the log; they were cut in
  two, so a password link copied from there did not work.
- The footer's validator links name the page to check; the browser never sent the
  address they relied on. They also have icons.
- The address of a new or renamed record has the Danish spelling whatever the
  language of the person saving it: `Rødgrød` is always `roedgroed`, also after
  "Regenerate slugs". Existing addresses stay as they are.
- A recipe, category, ingredient or unit called "Search" or "Deleted" is refused. It
  could be saved, but not opened, because its address belonged to another page.
- After a refused new name, correcting it and saving again works. It gave a "not
  found" page.
- Anybody could upload files without signing in, and fill the disk. Uploads now need an
  account.
- The forms for a new password, confirmation and unlocking no longer tell whether an
  address has an account. Sign-in does not either: it no longer says that an account is
  locked, or about to be.
- Recipe numbers must be whole, from 0 to 999,999. A very large one gave an error page,
  text was saved as 0 and negative numbers were accepted.
- An error page when a request had fields that ingredients, units or recipe rows do not
  have.
- The cleanup e-mail says how many records were removed.
- The log card on the dashboard is shown only when there are log files. In production,
  where there are none, its button did nothing.
- The user menu has no empty line for someone without a name.
- The ingredient and recipe lists no longer load descriptions, recipes and users that a
  page from the cache does not need.
- The translation test checked English only; it now checks Danish too.
- Deleting a user with "reassign" but no target is refused. It removed a user
  without recipes and then showed an error page.
- A new or renamed unit with the name of a deleted unit gets a message instead of
  an error page. Restore the deleted unit, or remove it for good, to use the name.
- A malformed search address (`?search[a]=1`) finds nothing instead of failing.
- The sitemap and the RSS and Atom feeds no longer set a session cookie, which
  kept a proxy from storing the sitemap.
- The "session expired" message follows the visitor's language.
- The Docker image could not start when the files in the checkout were readable only by their
  owner; the build now makes the code readable for the runtime user.
- Missing permission checks on several actions.
- Soft delete, restore, permanent delete and counter caches.
- Crashes on the search and category pages, removing a recipe's last ingredient,
  and deleting or restoring through Turbo.
- Account deletion form, unit restore button and inline edit cancel link.
- Missing messages after a failed save and after editing an ingredient, and
  missing translations on the account page.
- A wrong password showed no message on the sign-in page.
- Sign-up and password e-mails were sent from a placeholder address.
- The RSS and Atom feeds were not valid XML: the stylesheet line was written as
  escaped text. Atom entries also carried an empty author.
- A feed link only had to contain a web address, so a `javascript:` link was
  accepted. The whole link must now be `http` or `https`.
- Reassigning a deleted user's recipes did not update the new owner's recipe
  counts, and a recipe added during a delete caused an error page. Run
  `bin/rails maintenance:update_counters` to repair old counts.
- The dashboard cleanup runs at once and reports it, instead of being queued in
  memory and announced as pending.
- RSS and Atom readers could keep a copy of the feed for a year. They now
  revalidate it each time.
- The production asset initializer, which started itself again from its own
  subprocess.

### Security

- `rubyzip` 3.9.0 (GHSA-fmhr-2h97-2qjq); only the browser tests use it.
- `bootsnap` 1.27.1 (GHSA-g89x-j74c-fw84).
- Gem updates for CVE-2026-132825 (Ruby) and GHSA-xw3h-pgr9-3vg7 (Puma).

[Unreleased]: https://github.com/gundestrup/enterprise/compare/v1.6.0...main
[1.6.0]: https://github.com/gundestrup/enterprise/releases/tag/v1.6.0
[1.5.0]: https://github.com/gundestrup/enterprise/releases/tag/v1.5.0
[1.4.0]: https://github.com/gundestrup/enterprise/releases/tag/v1.4.0
[1.3.1]: https://github.com/gundestrup/enterprise/releases/tag/v1.3.1
[1.3.0]: https://github.com/gundestrup/enterprise/releases/tag/v1.3.0
[1.2.0]: https://github.com/gundestrup/enterprise/releases/tag/v1.2.0
[1.1.0]: https://github.com/gundestrup/enterprise/releases/tag/v1.1.0
[1.0.0]: https://github.com/gundestrup/enterprise/releases/tag/v1.0.0
