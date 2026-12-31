# Architecture

## Rendering and client behaviour

Pages are rendered by Rails, and Turbo does the rest with as little code as
possible:

- A successful create, update or delete redirects (`303 See Other` for `PATCH`
  and `DELETE`) with a flash message. The layout uses `turbo_refresh_scroll_tag :preserve`, so a redirect
  back to the same page keeps the scroll position.
- Delete and restore return to the list they came from (`redirect_back_or_to`),
  so its page and search are kept. `redirect_after_delete` covers buttons on the
  deleted record's own page, which go to the index instead.
- An invalid form renders its `new` or `edit` page with
  `422 Unprocessable Content`, and a message set by `render_invalid`.
- Every action leaves a flash message.
- Turbo Frames are used only for inline forms (categories, units, feeds and the
  ingredients of a recipe). A form or link inside a frame that changes more than
  the frame sets `data: { turbo_frame: "_top" }`.
- Turbo Streams are used only for an invalid inline form. Its `new` or `edit`
  Turbo Stream template replaces the form's frame, and
  `layouts/application.turbo_stream.erb` updates the message area.
- Anything that changes data is a form. `action_button` with `method:` renders
  `button_to`; without it, a link.
- A signed-out frame request cannot show the sign-in page inside its frame. Only
  then does that page call `turbo_page_requires_reload`, keeping the flash for
  the full reload.

Alpine holds small UI state. Use an inline expression (`x-data="{ open: false }"`)
for menus, tabs and auto-submit, and a component in
`app/javascript/components.js` only where browser globals are needed, which the
CSP build does not expose to attributes:

| Name | Kind | Purpose |
| ---- | ---- | ------- |
| `flash` | Alpine | Messages that close after five seconds |
| `themeToggle` | Alpine | Light, dark and LCARS, kept in `localStorage` |
| `live-search` | Stimulus | Sends the search while typing; the results are a Turbo Frame |
| `wake-lock` | Stimulus | Keeps the screen on while cooking |
| `rich-text` | Stimulus | Loads the Trix editor only on pages that have one, and refuses files that `PictureUploads` would refuse |

Adding an ingredient uses a native `<details>` element.

Bulma is vendored as plain CSS in `vendor/assets/stylesheets`; the app's own
styles are in `app/assets/stylesheets/application.css`.

## Models

- `SoftDeletable`: recipes, meals, ingredients, categories and units get
  `deleted_at`, `soft_delete`, `restore` and permanent delete.
- `Sluggable` (FriendlyId): readable URLs, with the Danish spelling in both languages
  (`roedgroed`). Names that are also a page, such as "Search", are refused. Old
  addresses are kept in `friendly_id_slugs` and redirect to the current one.
- `counter_culture`: stored counts. `Admin::Maintenance` repairs them, from the
  dashboard or with `maintenance:update_counters`.
- `positioning`: the order of feeds.

The parts of the recipe, category and ingredient lists that everybody sees are
cached as fragments in memory; see
[Caching](CACHING.md#fragment-caching-in-the-app-done) for the rules.

## Import from pasted text

`RecipeImportsController` takes pasted text, shows what was read for checking, and saves
it. Nothing is stored before the last step.

- `RecipeText` splits the text into name, ingredient lines, times and the rest. It is a
  set of rules for Danish and English, with no model and no outside service. It guesses:
  add a rule with a test when a common layout is read wrong.
- `RecipeMarkup` is used when the source of a web page is pasted. It reads the recipe that
  most sites describe for search engines (schema.org, as JSON-LD or microdata) and hands
  it to `RecipeText` as text.
- `RecipePage` fetches a page from a link. The address comes from a user, so it only
  connects to public IPv4 addresses, to the address it checked, and checks each redirect
  again. Fetch pages for users through it, never with `Net::HTTP` or `URI.open` directly.
- `RecipeImport` matches the names with the existing ingredients, and saves the recipe,
  its lines and the new ingredients in one transaction. A deleted ingredient with the
  same name is restored. Lines that are left out, and details that a row has no field for
  ("Løg: skåret i tern"), are kept in the description. So is the whole line when the user
  gives the ingredient another name.
- This is the one way for a user who is not an administrator to create an ingredient, and
  only for a row where they chose to add it. It gets `approved: false` until an
  administrator approves it. It can be used and is shown like any other meanwhile.

## Servings and scaling

`recipes.servings` is optional. When it is set, the recipe page scales the amounts in the
browser (`servings_controller.js`) from the number in each row's `data-quantity`. Nothing
is saved, so the page can still be cached for visitors. Amounts written in the
description are not scaled.

## Find by ingredients

`RecipeFinder` filters and orders the recipes for `/recipes/find`. It reads all ingredient
lines of the recipes in Ruby, which is right for a few hundred recipes; move it to SQL
when that is no longer quick. Ingredients match exactly, never by part of a name, and
those marked `basic` are not counted as missing. The page works without a script, and the
address holds the whole search.

## Ingredient suggestions

`IngredientSuggestions` answers "did you mean" for both ingredient boxes: names that hold
what was typed, then names one or two letters away, also written the other way round
("Fløde, piske" for "piskefløde"). It compares every name in Ruby. A suggestion is never
chosen automatically, and nothing matches a different kind, such as "brunt sukker" to
"Sukker". Recipe search itself is not fuzzy; when it finds nothing, `RecipeSpelling`
changes the unknown words to near ones from the recipe and ingredient names, and offers the
result as a link if it finds something.

## Database

SQLite, in `storage/`. Name columns and `users.email` use the `NOCASE`
collation for sorting and unique indexes. `config/initializers/sqlite_unicode.rb`
adds `unicode_lower`, used by `ApplicationRecord.containing` and by
`validates uniqueness: { case_sensitive: false }`, so æ, ø and å match in any
case. The schema does not depend on it, so the `sqlite3` command can open the
files. `db/migrate` starts with one migration that creates the whole schema of
December 2026; the 78 before it, written for MySQL, are gone.
`lib/original_import.rb` imports the original program's data from a SQLite copy of its
MySQL database (`db:import_original`).
`lib/database_backup.rb` writes consistent copies of the database (`VACUUM INTO`): `db:dump`
to `storage/dumps/` and `db:backup`, before each deploy, to `storage/backups/`. Git ignores
both.

Recipe search is full text (FTS5) through `activerecord-searchable`. The index,
`recipe_search_index`, holds each recipe's name, description and ingredient
names. It uses the trigram tokenizer, so a word also matches inside
a longer one, which Danish compounds need; shorter words than three letters are
matched without the index. `config/initializers/searchable.rb` stops the gem
dropping non-English letters. The index follows the model callbacks: after
writing recipes with SQL or `insert_all`, run `Recipe.reindex_all`. Category,
unit and ingredient searches do not use it. Vector search is not built into
SQLite; it needs an extension such as `sqlite-vec`.

`Admin::Cleanup` ends with `PRAGMA optimize`, which updates SQLite's row counts
per index. Without them SQLite picked the `deleted_at` index for most lists,
though nearly every record matches it. With 53 recipes the gain is small (1.3 to
1.1 ms for the queries of eight pages); it matters more as the data grows.

A category or ingredient can be deleted once only deleted recipes use it.
`Recipe#restore` brings them back with the recipe, and `Category` refuses a
permanent delete while a deleted recipe belongs to it.

## Hosting

```text
visitor -> reverse proxy (TLS, compression) -> kamal-proxy -> app
```

Kamal deploys one container to one server, because SQLite is a file. kamal-proxy
picks the app by hostname and switches to a new version when its `/up` answers. `/health`
(`HealthController`) also tries the database, cache and storage, for a monitor with a key.
The database, uploads and pre-deploy backups are in the `enterprise_storage`
volume. The app side is `config/deploy.yml` and `.kamal/`. Steps are in [Installation](INSTALLATION.md#kamal).

## Web server

The app runs on Puma, the Rails default, behind a reverse proxy that handles
TLS, HTTP/2, HTTP/3 and compression. The hop from the proxy to the container
is plain HTTP/1.1, so the server does not need those protocols.

Puma, Itsi, Iodine and Falcon were compared on 2026-12-15 in the same Docker
image, each with one worker and 3 threads, on 300 recipes (a busy machine, so
read the speeds as an order, not as numbers):

| Server | Memory idle | Memory under load | Speed | HTTP/2 | Compression |
| ------ | ----------- | ----------------- | ----- | ------ | ----------- |
| Puma | 141 MiB | 173 MiB | baseline | no | none |
| Itsi 0.2.27 | 140 MiB | 186 MiB | 1.3 to 1.5 times | yes | none by default |
| Iodine 0.8.7 | 151 MiB | 195 MiB | 1.3 to 1.6 times | no | Brotli |
| Falcon 0.57 | 158 to 164 MiB | 187 to 192 MiB | 2 to 2.7 times | yes | gzip |

None of them offers HTTP/3. Rails takes about 140 MiB whatever the server, so
none saves memory. Puma stays: it is the most tested and the smallest under
load.

Size of what each server adds to the image (gems with their dependencies, on
arm64 Linux): Puma 3 MB, Falcon 7 MB (27 gems), Iodine 18 MB (compiled on
install), Itsi 131 MB (a prebuilt native binary of 130 MB). The base image
`ruby:3.4.13-slim` is 184 MB and the whole app image about 600 MB.

CPU and load, in a second run with 8 CPUs given to Docker (the host was
overloaded, so each container got well under one core, and the speeds are
lower than a quiet machine would give). Pages per second per fully used core,
worked out from CPU use: Puma 58, Itsi 70, Iodine 75, Falcon 44. Falcon looked
fastest earlier only because it used more CPU (about 105 percent against 40
to 55 percent). A typical recipe page costs 15 to 25 ms of CPU.

| Server | 1 connection | 8 | 32 | 128 busy connections |
| ------ | ------------ | - | -- | -------------------- |
| Puma | 32/s, p50 28 ms | 25/s, 0.3 s | 27/s, 1.2 s | 24/s, 5.4 s, no errors |
| Itsi | 33/s, 27 ms | 38/s, 0.2 s | 37/s, 0.9 s | 503 for requests past its queue (see below) |
| Iodine | 32/s, 29 ms | 29/s, 0.2 s | 33/s, 0.9 s | 32/s, 4.3 s, no errors |
| Falcon | 40/s, 20 ms | 46/s, 0.2 s | 45/s, 0.6 s | 45/s, 2.9 s, no errors |

Past about eight simultaneous requests the extra connections only queue and
wait, because one Ruby process runs one request at a time per core. Memory
stays flat: about 200 to 230 MB with 128 busy connections.

1000 idle keep-alive connections cost little on Puma (+4 MB), Iodine (+5 MB)
and Itsi (+8 MB), and more on Falcon (+58 MB, about 58 KB each). All answered
a fresh request in under 25 ms with them open. For more throughput, add Puma
workers (`WEB_CONCURRENCY`), one per core; their memory was not measured.

Why Itsi failed at 128 connections: it keeps at most 30 waiting requests per
thread (`ruby_thread_request_backlog_size`, 90 with 3 threads) and answers
`503 Service Unavailable` at once for the rest. With 128 simultaneous clients
about half the requests got a 503. With
`ruby_thread_request_backlog_size 500` in `Itsi.rb` there were no errors and
the requests waited like they do on Puma. An `Itsi.rb` also needs
`rackup_file "config.ru"`; without it Itsi serves its own welcome page with a
200 status, which looks very fast and is not the app.

Tuning tried (the machine was overloaded, so differences under about 30 percent
are noise): 1, 3 or 5 threads, Itsi's out-of-band GC and `MALLOC_ARENA_MAX=2`
made no clear difference in speed. `MALLOC_ARENA_MAX=2` saved about 6 MB on
Puma and Itsi. YJIT was already on, from the Rails defaults. jemalloc was
measured separately (below). The real levers are one worker per core and a backlog that fits the
number of clients. Falcon (`--count`, `--forks`, `--threads`, fiber isolation)
and Iodine (`-w`, `-t`) have similar settings that were not measured.

Fiber mode was tested on Itsi (`fiber_scheduler true`, with Rails set to
`isolation_level = :fiber`), because fibers only help when requests wait on
I/O and this app's requests spend their time on CPU and SQLite in the same
process. As expected it did not help: per CPU used it was slower than the
blocking threads (about 27 to 31 pages a second per core against 40 at 8
connections, and 54 to 59 against 70 at 128), and it used 10 to 27 MB more
memory under load. The hybrid mode (a fiber pool next to the threads) answered
503 for some requests even with a backlog of 500; the cause was not
investigated. Fiber mode needs the extra `itsi-scheduler` gem; without it
Itsi stops with `cannot load such file -- itsi/scheduler`.

The best remaining speed-up is caching public pages in the reverse proxy, which
the app now allows for visitors without a session; see [Caching](CACHING.md).

jemalloc (`LD_PRELOAD` of `libjemalloc.so.2` in the image) was measured against
the default allocator with Puma, 3 threads and two minutes of mixed load, twice
each: about 150 MB idle and 205 to 221 MB loaded without it, 153 to 161 MB idle
and 220 to 229 MB loaded with it, so it saved nothing in that test. The image
uses it all the same, as the Dockerfile that Rails generates does, to limit growth over
days of uptime. That effect has not been measured here.

Notes if this is revisited:

- Falcon needs `config.active_support.isolation_level = :fiber`, which was not
  tested, and OpenSSL headers (`libssl-dev`) to build in Docker.
- Iodine's search load test gave no result and was not investigated.
- Itsi is still a 0.x release; Bundler chose 0.2.7 until 0.2.27 was pinned.
- Keep the SQLite file on a local volume with one app container.

## Languages

`BrowserLocale` (a controller concern) picks the language of each request from
`Accept-Language`: the preferred language the app has (`en`, `da`), else English.
The language menu in the navbar links to `LocalesController` (`GET /locale/:locale`),
which sets a `locale` cookie, saves the language in `users.locale` for a signed in
user, and redirects back. The order is: the user's saved language, cookie, the
`Accept-Language` header, English. It is a link, not a form, because public pages
have no CSRF token. There is no URL prefix, so one address serves both
languages. `PublicCaching` leaves a request with the cookie private.
`BrowserLocale` sets `Pagy::I18n.locale` too, and every response says
`Vary: Accept-Language`. A shared cache must therefore keep a copy per language
or skip Danish; `docs/CACHING.md` does the latter for Cloudflare, which ignores
`Vary`. The fragment caches include `I18n.locale` in their keys. See
[CONTRIBUTING.md](../CONTRIBUTING.md#translations) for how texts are written.
The JavaScript has no texts of its own: the views pass them in `data-` attributes.

## Pagination

The application uses [Pagy](https://github.com/ddnexus/pagy), not Kaminari.
Pagy is declared in `Gemfile` and its methods are included in
`ApplicationController`.

Lists use `paginate_collection` in `ApplicationController`: 12 records per page,
10 for ingredients. It shows the last page when a later one is asked for, for
example after deleting the only record there. Recipe search paginates its three
tabs separately with `pagy`. `config/initializers/pagy.rb` sets 10 for any call
that gives no limit.

Views show the links with `shared/_pagination`. Do not use legacy Kaminari APIs such as `.page(...).per(...)`, `paginate`, or
`page_entries_info`.

## Admin

`/admin` is for administrators only. It shows soft-deleted records and, where
there are log files, their sizes, runs the maintenance tasks and turns public sign-up on or off
(`SiteSetting`). The tasks run in the request. `CleanupJob` wraps
`Admin::Cleanup` and e-mails the administrators; its mails go through the
default in-memory queue, which a restart empties. The cleanup also runs
`User.delete_unconfirmed`, which leaves administrators, disabled accounts and owners of
recipes alone, and removes errors not seen for 90 days.

Errors go to the `rails_error_dashboard` engine, mounted at `/red`, through Rails' own error
reporter. It has a second SQLite database (`error_dashboard` in `config/database.yml`), with
its migrations in `db/error_dashboard_migrate` and its schema in
`db/error_dashboard_schema.rb`. The settings, the administrator check and the wider Content
Security Policy for its pages are in `config/initializers/rails_error_dashboard.rb`. An error
the app handles itself is only kept when reported with `severity: :error`:
`Rails.error.report(error, severity: :error)`.

The sign-up form has a hidden field, rate limits and, when its keys are set, Cloudflare
Turnstile (`app/services/turnstile.rb`). Only that page's Content Security Policy allows
Cloudflare, so the page is loaded without Turbo. The `Permissions-Policy` header is set in
`config/application.rb`, because Rails still sends it under its old name.

`Users::DeletionService` deletes a user, after moving or permanently deleting
their recipes. It saves recipes one by one so the stored counts follow.

## API

`/api/v1` answers with JSON ([API](API.md)). `Api::BaseController` builds on
`ActionController::API`: no session, no language and no HTML. `ApiKey` stores a SHA-256
fingerprint, which is enough for a long random key, and belongs to the user it acts as.
The key for `/health` is a setting instead, because `/health` must answer when the database
does not.

## Feeds

`/feeds.xml` (RSS) and `/feeds.atom` are built with Builder and link the
stylesheet `app/assets/feeds/feeds.xsl`. Readers revalidate on every request
(`stale?` with an ETag only, since removing a feed does not change the newest
update time).

## Tests

| Folder | Covers |
| ------ | ------ |
| `test/controllers` | Each controller's actions: what is shown and stored |
| `test/integration` | Permissions, sign-in and sign-up, inline forms |
| `test/models`, `test/services`, `test/jobs` | Rules without a request |
| `test/helpers` | `action_button` |
| `test/lib`, `test/mailers` | Data import and e-mail senders |
| `test/system` | Clicking through the app in headless Chrome |

## Known gaps

- `meals.quantity` is a text column, so amounts are compared and stored as text.
- There are no database foreign keys between the application's own tables.
- Sorting by name ignores case for A to Z only, and does not follow the Danish
  alphabet. Searches do not ignore accents (`cafe` does not find `café`).

See also [Dependencies](DEPENDENCIES.md).
