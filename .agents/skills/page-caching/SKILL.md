---
name: page-caching
description: Keep cached pages correct in this app - fragment caches (cache blocks and their keys), pages marked public for a shared cache (PublicCaching, cache_publicly), Vary and language, cookies, CSRF tokens, and script nonces and hashes in the Content Security Policy. Use when adding or changing a cache block, anything shown inside one, a public list or show page, the layout, an inline script, or a cookie or session value, and when a page shows old, wrong-language or someone else's content.
---

# Page caching

Two caches can show a wrong page: fragments in the app's memory, and whole pages in a
shared proxy. The full rules are in [Caching](../../../docs/CACHING.md). A mistake here
can show one person's page to another, so test both.

## Fragments

`cache [I18n.locale, record, ...] do` is used in `recipes/_recipe`,
`categories/_category`, `ingredients/_ingredient` and `ingredients/_ingredient_details`.

- `I18n.locale` comes first in every key.
- Nothing in the block may depend on who is signed in: no buttons, forms, tokens or
  `current_user`. Put those after the block.
- Everything the block shows must change the key. When it shows another record:

  | It shows | Do this |
  | -------- | ------- |
  | One other record | Add it to the key: `[I18n.locale, recipe, recipe.category]` |
  | A count | Add the count, or `touch: true` on the counter |
  | Names of many records | Touch the parent when one changes, as `Ingredient` does for its recipes |
  | Any recipe | `recipes_cache_version` |

- Load what only the block shows inside the block. A controller that preloads it does the
  work on every request, cached or not. In a list, load it for the whole page on the
  first call, as `recipes_using` does, or a page that is not cached gets slower.
- `update_columns` and `update_all` do not change `updated_at`, so the old fragment
  stays. Set `updated_at` too, as `Ingredient.refresh_active_counts` does.
- The store is memory in one Puma process. With `WEB_CONCURRENCY` above 1 each process
  has its own, which is safe because the keys change, not the stored parts.

Add a case to `test/integration/fragment_caching_test.rb` for each thing the block shows.
The test environment has no cache store, so a normal test does not notice a wrong key.

## Public pages

`cache_publicly only: %i[index show]` marks a page as public for 60 seconds, for a
visitor with no session, no `locale` cookie and no sign-in. Such an answer has no
session, cookie, CSRF token or nonce.

- On such a page a visitor must not see a form that changes data: it would have no
  token. Use a link, as the language switch does.
- Do not write to `session` or `flash` there: nothing is saved. Do not set a cookie
  either: a proxy could hand it to the next visitor.
- The page may vary by `Accept-Language` only. If it depends on something else, such as
  another header or the time, do not make it public.
- Add the page to `public_paths` in `test/integration/public_caching_test.rb`.

## Inline scripts

- In the layout: inside `hashed_inline_scripts`, with `javascript_tag nonce: true`. A
  public page has no nonce, so the script is allowed by its hash.
- In another view: avoid it. Use Alpine or Stimulus
  ([pages-and-forms](../pages-and-forms/SKILL.md)).
- Do not add `'unsafe-inline'` or `'unsafe-eval'` to the script policy to silence an
  error.

## Languages

`BrowserLocale` picks the language: the user's saved one, the `locale` cookie,
`Accept-Language`, then English. A new language also goes in the Cloudflare rule in
`docs/CACHING.md`, because Cloudflare ignores `Vary`.

## Check

```bash
bin/rails test test/integration/public_caching_test.rb test/integration/fragment_caching_test.rb test/integration/locale_test.rb
```

To see the headers, start the server and run `curl -sI http://localhost:3000/recipes`:
there must be no `Set-Cookie`.
