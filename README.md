# Enterprise <a href="https://gundestrup.github.io/flow/"><img align="right" src="https://gundestrup.github.io/flow/assets/badges/part-of-flow.svg?v=2" alt="Part of Flow software" height="40"></a>

[![CI](https://github.com/gundestrup/enterprise/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/gundestrup/enterprise/actions/workflows/ci.yml)
[![Quality Gate](https://sonarcloud.io/api/project_badges/measure?project=gundestrup_enterprise&metric=alert_status)](https://sonarcloud.io/dashboard?id=gundestrup_enterprise)
[![Coverage](https://sonarcloud.io/api/project_badges/measure?project=gundestrup_enterprise&metric=coverage)](https://sonarcloud.io/dashboard?id=gundestrup_enterprise)
[![Codecov](https://codecov.io/gh/gundestrup/enterprise/graph/badge.svg)](https://codecov.io/gh/gundestrup/enterprise)
[![CodeFactor](https://www.codefactor.io/repository/github/gundestrup/enterprise/badge)](https://www.codefactor.io/repository/github/gundestrup/enterprise)
[![Semgrep](https://img.shields.io/badge/security-Semgrep-informational)](https://semgrep.dev/)
[![Version](https://img.shields.io/github/v/release/gundestrup/enterprise?label=version)](CHANGELOG.md)
[![Ruby 3.4](https://img.shields.io/badge/ruby-3.4-cc342d?logo=ruby&logoColor=white)](https://www.ruby-lang.org/)
[![Rails 8.1](https://img.shields.io/badge/rails-8.1-d30001?logo=rubyonrails&logoColor=white)](https://rubyonrails.org/)
[![SQLite](https://img.shields.io/badge/database-SQLite-003b57?logo=sqlite&logoColor=white)](https://sqlite.org/)
[![Style: rubocop-rails-omakase](https://img.shields.io/badge/style-rubocop--rails--omakase-informational)](https://github.com/rails/rubocop-rails-omakase)
[![License: AGPL-3.0-or-later](https://img.shields.io/badge/license-AGPL--3.0--or--later-blue.svg)](LICENSE)

A personal recipe application: recipes, ingredients, categories, units and
feeds, with full-text search and an admin dashboard. It is a server-rendered
Rails 8.1 app on SQLite, using Hotwire, Bulma and a little Alpine.js.

## Features

- Recipes with a rich text description, pictures, ingredients with amounts,
  nutrition and time.
- Import of a recipe from a link or pasted text, in Danish or English.
- Find recipes by their ingredients, best match first.
- Search in names, descriptions and ingredients, also inside compound words.
- Deleted records can be restored before they are removed for good.
- Accounts with e-mail confirmation, and administrators who manage the content.
- Protection against false sign-ups, with Cloudflare Turnstile as an option.
- English and Danish, chosen by the browser's language or with a flag in the menu.
- An [API](docs/API.md) that lets other programs read the recipes, with keys from an administrator.
- RSS and Atom list of feeds, light, dark and LCARS themes, and a button that
  keeps the screen on while cooking.

## Quick start

With Ruby 3.4.13, Bundler and libvips installed:

```bash
bin/setup
```

This installs the gems, prepares the database and starts the server on
<http://localhost:3000>. Then [create the first
administrator](docs/INSTALLATION.md#first-administrator).

## Documentation

| Document | For |
| -------- | --- |
| [Usage](docs/USAGE.md) | People using the site, and its administrators |
| [Installation](docs/INSTALLATION.md) | Setting up, deploying, data, backup and upgrades |
| [Contributing](CONTRIBUTING.md) | Developers: tests, style and workflow |
| [Architecture](docs/ARCHITECTURE.md) | How the application is built |
| [API](docs/API.md) | Reading the recipes from another program |
| [Caching](docs/CACHING.md) | Caching public pages in the reverse proxy |
| [Dependencies](docs/DEPENDENCIES.md) | What it relies on, licences and updates |
| [Changelog](CHANGELOG.md) | What has changed |
| [Agent instructions](AGENTS.md) | Coding agents |

The original program (Rails 2) is on the [`legacy`](https://github.com/gundestrup/enterprise/tree/legacy)
branch. [Moving from MySQL](docs/INSTALLATION.md#moving-from-mysql) explains how to bring its
data along.

## License

Copyright (C) Svend Gundestrup.

Free software under the GNU Affero General Public License, version 3 or later
(AGPL-3.0-or-later); see [LICENSE](LICENSE). If you run a changed version that
others use over a network, you must offer them its source code.
