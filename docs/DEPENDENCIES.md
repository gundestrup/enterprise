# Dependencies

What the application relies on, and why. Versions are not repeated here: see
`Gemfile.lock`, `config/importmap.rb` and the vendored files.

## System

| Software | Version | Used for | Licence |
| -------- | ------- | -------- | ------- |
| Ruby | 3.4.13 | Runtime | Ruby / BSD-2-Clause |
| SQLite, with FTS5 | from the `sqlite3` gem | Database and search | Public domain |
| libvips | 8.x | Picture variants | LGPL-2.1 |
| jemalloc | from Debian | Memory allocator, in the Docker image only | BSD-2-Clause |
| Brotli | from Debian | Compresses CSS and JavaScript when the image is built | MIT |
| Docker | current | Building and running the image; Kamal needs it on both machines | Apache-2.0 (engine) |
| Node.js | any current | Markdown lint only | MIT |
| Chrome or Chromium | current | Browser tests only | |

## Ruby gems: runtime

| Gem | Used for | Licence |
| --- | -------- | ------- |
| `rails` | Framework | MIT |
| `puma` | Web server | BSD-3-Clause |
| `sqlite3` | Database driver | BSD-3-Clause |
| `propshaft` | Assets | MIT |
| `importmap-rails` | JavaScript without a build step | MIT |
| `turbo-rails` | Hotwire Turbo | MIT |
| `stimulus-rails` | Hotwire Stimulus | MIT |
| `devise` | Accounts | MIT |
| `devise-i18n` | Devise texts in English and Danish | MIT |
| `rails-i18n` | Danish dates, numbers and validation messages; comes with `devise-i18n` | MIT |
| `activerecord-searchable` | Full-text search | MIT |
| `friendly_id` | Readable web addresses | MIT |
| `counter_culture` | Stored counts | MIT |
| `positioning` | Order of feeds | MIT |
| `pagy` | Pagination | MIT |
| `lucide-rails` | Icons (Lucide, ISC) | MIT |
| `image_processing` | Picture variants | MIT |
| `ruby-vips` | libvips binding | MIT |
| `bootsnap` | Faster boot | MIT |
| `rails_error_dashboard` | Keeps errors and shows them at `/red` | MIT |
| `dotenv` | Reads the production settings in `.env.local` | MIT |

`activerecord-searchable` is young. `config/initializers/searchable.rb` corrects
its handling of non-English letters; check that file and run the tests when
updating it.

After updating `rails_error_dashboard`, copy its new migrations with
`DATABASE=error_dashboard bin/rails rails_error_dashboard:install:migrations`, then run
`bin/rails db:migrate`. Its installer would overwrite our settings. When it loads other
scripts than before, `test/integration/error_dashboard_test.rb` fails: correct the addresses
in `config/initializers/rails_error_dashboard.rb`. Its pages load Bootstrap, Chart.js,
chartkick, highlight.js and Stimulus from cdn.jsdelivr.net.

## Ruby gems: development and test

| Gem | Used for | Licence |
| --- | -------- | ------- |
| `rubocop-rails-omakase` | Style; brings `rubocop` | MIT |
| `brakeman` | Security scan | Brakeman Public Use License |
| `bundler-audit` | Known gem vulnerabilities | GPL-3.0-or-later |
| `i18n-tasks` | Finds missing and unused translations | MIT |
| `debug` | Debugger | Ruby / BSD-2-Clause |
| `kamal` | Deployment, from your machine | MIT |
| `web-console` | Console on error pages | MIT |
| `capybara` | Browser tests | MIT |
| `selenium-webdriver` | Drives Chrome | Apache-2.0 |
| `simplecov` | Coverage | MIT |
| `simplecov-cobertura` | Coverage in the format Codecov reads | Apache-2.0 |

`brakeman` and `bundler-audit` are tools that are not shipped with the app; read
their licences before redistributing them.

## JavaScript and CSS

There is no `package.json` and no Node build.

| Library | Comes from | Licence |
| ------- | ---------- | ------- |
| Alpine.js (CSP build) | `vendor/javascript` | MIT |
| Bulma | `vendor/assets/stylesheets` | MIT |
| Turbo, Stimulus | gems | MIT |
| Trix, Action Text | gems | MIT |

## Adding and updating

Prefer what Rails and the installed gems already do.

```bash
bundle outdated --only-explicit          # gems with newer versions
bundle update <gem>                      # update one gem
bin/importmap outdated                   # JavaScript pins
bin/bundler-audit check --update         # known gem vulnerabilities
bin/importmap audit                      # known JavaScript vulnerabilities
```

For Alpine, run `bin/importmap pin @alpinejs/csp@<version>`, which downloads it
to `vendor/javascript`. For Bulma, replace
`vendor/assets/stylesheets/bulma.min.css` with the file from a release.

Dependabot suggests newer gems and GitHub Actions once a week in pull requests
(`.github/dependabot.yml`), and security fixes at once.

After an update run `bin/ci`, update this page and record notable changes in the
[changelog](../CHANGELOG.md). A new Ruby version goes in `.ruby-version`,
`Gemfile`, `Dockerfile` and the CI workflow. `test/lib/documentation_test.rb` fails when
this list of gems, or a Ruby or Rails version in the documentation, is not up to date.
