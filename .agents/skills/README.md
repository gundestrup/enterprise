# Project skills

Skills that only make sense in this repository go here, one folder each:
`.agents/skills/<name>/SKILL.md`, following the
[Agent Skills specification](https://agentskills.io/specification).

`.claude/skills` is a symlink to this folder, because Claude Code looks there.
Devin reads `.agents/skills` directly. Do not add copies under `.devin`,
`.windsurf` or other tool folders.

## The skills

| Skill | For |
| ----- | --- |
| [records](records/SKILL.md) | Models, migrations, deleting and restoring, slugs, stored counts, feed order |
| [recipe-search](recipe-search/SKILL.md) | Full-text search, and matching text in any case |
| [pages-and-forms](pages-and-forms/SKILL.md) | Controllers, views, inline forms, buttons, pagination, scripts, texts |
| [page-caching](page-caching/SKILL.md) | Cached parts and public pages, cookies, script policy |
| [accounts](accounts/SKILL.md) | Sign-in, roles, sign-up, deleting users, account e-mails |
| [testing](testing/SKILL.md) | Where a test goes, helpers, browser tests |
| [deploy-and-data](deploy-and-data/SKILL.md) | Kamal, backups, dumps, maintenance, updating gems |

Which skill covers a gem:

| Gem | Skill |
| --- | ----- |
| `friendly_id`, `counter_culture`, `positioning`, `sqlite3` | `records` |
| `activerecord-searchable` | `recipe-search` |
| `pagy`, `lucide-rails`, `importmap-rails`, `turbo-rails`, `stimulus-rails`, `i18n-tasks`, Action Text | `pages-and-forms` |
| `devise`, `devise-i18n` | `accounts` |
| `capybara`, `selenium-webdriver` | `testing` |
| `kamal` | `deploy-and-data` |

The other gems need no instructions of their own; see
[Dependencies](../../docs/DEPENDENCIES.md).

## Writing one

- Say what to do and what goes wrong. Link to `docs/` for how it works and why, so that
  nothing is explained twice.
- The `description` decides when an agent opens the skill: name the tasks and words that
  should lead to it.
- Try a claim about a gem on the installed version before writing it down.
- Change the skill together with the code it describes.

General framework skills are shared between projects and installed per user in
`~/.agents/skills`, not copied into the repository. Claude Code reads them through links
in `~/.claude/skills`. Their sources and licences are recorded with the installed copies.

Project instructions in [AGENTS.md](../../AGENTS.md) take precedence over a
generic skill.
