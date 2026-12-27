# Caching public pages in the reverse proxy

A recipe page costs the app 15 to 25 ms of CPU, so one core serves about 45 to
75 pages a second whatever the web server is (see
[Architecture](ARCHITECTURE.md#web-server)). A page served from the proxy's
cache costs the app nothing. The recipes are public, so this is the one change
expected to help more than any server setting.

**Status:** the app side (step 1) is built and tested. The proxy settings
(step 2, nginx, Caddy or Cloudflare) are a recipe: the nginx block passed
`nginx -t` before the `locale` cookie was added, and has not been tried against
the running site.

The Kamal setup (see [Architecture](ARCHITECTURE.md#hosting)) has no page cache:
kamal-proxy does not cache, and neither does a standard Caddy in front of it. Step 2 is in
use only when the proxy in front is set up as below.

## Why a proxy cannot cache a Rails page as it is

By default Rails marks a page `private`, sets a session cookie for every visitor
and puts a CSRF token in the layout. Most proxies refuse to store a response with
`Set-Cookie`, and forcing them to would give the next visitor the first visitor's
session cookie and token. Never turn off the cookie check (such as
`proxy_ignore_headers Set-Cookie`) on its own. Pages that are not listed in step 1
still behave this way.

## Step 1: the app (done)

`PublicCaching` (`app/controllers/concerns/public_caching.rb`) is used by the
list and show pages of recipes, categories, ingredients and units, with
`cache_publicly only: %i[index show]`. For a request that has no session cookie,
no `locale` cookie and no signed in user it:

- does not create a session, so there is no `Set-Cookie`;
- sends `Cache-Control: max-age=0, public, s-maxage=60` and
  `X-Accel-Expires: 60`. The browser must ask again, otherwise a visitor who
  signs in would be shown the signed out page from the browser's own cache.
  Only the shared cache keeps the page, for 60 seconds;
- leaves out the CSRF token: a signed out page has no form that needs it;
- leaves out the script nonce. The nonce is kept per session, so a cached page
  cannot have one. Its inline scripts (the theme script and the import map) are
  allowed by hash instead: `hashed_inline_scripts` in the layout adds the hashes
  to the `Content-Security-Policy` header. A new inline script in the layout
  must be rendered inside it.

Any request with the session or `locale` cookie, or a signed in user, stays
`private`, with token and nonce. The page is in the language of the browser, and
the response says `Vary: Accept-Language, Accept, X-Requested-With`. Sign-in, sign-up, search and everything that
changes data are not marked public.

`test/integration/public_caching_test.rb` and a browser test in
`test/system/navigation_test.rb` guard this, including that signing in from a
cached page works with the token checks on.

## Step 2: the proxy

Only requests without a session or `locale` cookie are served from the cache or stored in
it, so signed-in users and administrators always reach the app and see their own
changes at once. Visitors see a changed recipe within a minute.

### nginx

```nginx
proxy_cache_path /var/cache/nginx/enterprise levels=1:2 keys_zone=enterprise:10m
                 max_size=200m inactive=10m use_temp_path=off;

server {
  # ...TLS, http2 and http3 as usual...

  location / {
    proxy_pass http://127.0.0.1:3000;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;

    proxy_cache enterprise;
    proxy_cache_methods GET HEAD;
    proxy_cache_key "$scheme$host$request_uri";
    proxy_cache_bypass $cookie__enterprice_rails_session $cookie_remember_user_token $cookie_locale;
    proxy_no_cache     $cookie__enterprice_rails_session $cookie_remember_user_token $cookie_locale;
    proxy_cache_lock on;
    proxy_cache_use_stale error timeout updating http_500 http_502 http_503;
    proxy_cache_background_update on;
    add_header X-Cache-Status $upstream_cache_status always;
  }

  # Never cache sign-in, administration or anything that changes data.
  location ~ ^/(d|admin)/ {
    proxy_pass http://127.0.0.1:3000;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;
  }
}
```

nginx takes the 60 seconds from `X-Accel-Expires`, and does not store a response
that has `Set-Cookie` or is `private`, so it stays safe if a page is missed. It
follows `Vary`, so it keeps a copy for each `Accept-Language` header it sees; the
`locale` cookie is a choice that `Vary` does not cover, so it is bypassed. The
`remember_user_token` cookie belongs to someone who chose "remember me" and may
have no session cookie yet; such a request goes to the app. Check the syntax with
`nginx -t` before reloading.

### Caddy

Caddy has no built-in cache. Build it with a cache module such as Souin
(`github.com/darkweak/souin/plugins/caddy`), set a default TTL of one minute,
and skip requests that carry the `_enterprice_rails_session`,
`remember_user_token` or `locale` cookie. Also make sure that the module follows
`Vary: Accept-Language`, or skip requests whose `Accept-Language` contains `da`;
otherwise a visitor can get a page in the wrong language. The app sends `s-maxage=60`, which Souin follows. Check the
module's documentation for the exact settings; they were not tried here.

### Cloudflare (free plan)

Cloudflare does not cache HTML unless a Cache Rule says so, and it ignores
`X-Accel-Expires`. It does follow `s-maxage`, which the app sends, and it never
stores a response with `Set-Cookie`, which the public pages do not have. This
section comes from Cloudflare's documentation and was **not tried on the live
site**. The free plan allows 10 Cache Rules. Make two, in this order:

1. **Bypass cache** when the request has a session or remember-me cookie, when
   the path starts with `/admin`, `/d/` or `/users`, or when the visitor chose
   a language by hand (the `locale` cookie), or when the browser asks
   for Danish: an expression such as
   `http.cookie contains "_enterprice_rails_session"` or
   `http.cookie contains "remember_user_token"` or
   `http.cookie contains "locale="` or
   `any(http.request.headers["accept-language"][*] contains "da")`. The app
   answers in the language of `Accept-Language` and sends `Vary: Accept-Language`,
   but Cloudflare ignores `Vary` and would hand the English copy to a Danish
   visitor. This rule keeps Danish visitors away from the cache; every other
   visitor gets the English page. When a third language is added, add it here.
2. **Eligible for cache** for `GET` of `/`, `/recipes`, `/categories`,
   `/ingredients` and `/units`, with Edge TTL set to use the origin's
   `Cache-Control`.

Two things to check before trusting it:

- **Minimum edge time.** The documentation lists 2 hours as the minimum Edge TTL
  on the free plan. If that applies to `s-maxage=60`, an edited recipe stays old
  at the edge for up to two hours, and you must purge after edits. Test it, as
  below.
- **`Vary`.** Cloudflare ignores `Vary` unless a rule says otherwise, and the
  pages also send `Vary: Accept, X-Requested-With`. A Turbo or `fetch` request for a
  cached address could be answered with the full cached page. If you see that,
  put such requests in the bypass rule.

Test with a path that does not matter. Run `curl -sI https://your.domain/recipes`
twice and read `cf-cache-status`: the first should say `MISS`, the second `HIT`.
Then edit a recipe and request the page again to see how long the old one
lasts. `DYNAMIC` means the rule did not match; `BYPASS` means the response was
not cacheable. A browser still asks again every time, because of `max-age=0`.

## Fragment caching in the app (done)

Without a caching proxy, which standard Caddy is, the app caches the part of the
list pages that everybody sees. In production `config.cache_store` is a
64 MB memory store, which suits one Puma process; the cache starts empty after a
restart. A card on `/recipes`, a row on `/categories` and an entry on
`/ingredients` are rendered once and reused. Measured on a seeded copy of the
site (300 recipes, 2,400 meals), 3 Puma threads, 4 connections, on the
developer's Mac, two runs each:

| Page | Before (pages/s) | After (pages/s) |
| ---- | ---------------: | --------------: |
| `/recipes` | 11 to 13 | 62 to 63 |
| `/recipes?page=2` | 12 to 14 | 67 to 71 |
| `/categories` | 20 to 22 | 37 to 57 |
| `/ingredients` | 4 | 24 to 25 |

The process grew from about 170 MB to about 195 MB. The numbers are relative;
the machine was not otherwise idle.

Rules that keep it correct:

- A cached part has no button, form or token. The edit and delete buttons are
  rendered outside it, because they depend on who is signed in and carry a CSRF
  token.
- The key starts with `I18n.locale`, so each language has its own copy.
- The key follows everything the part shows: the recipe and its category, the
  category and its recipe count, the ingredient and the newest change to any
  recipe (`recipes_cache_version`). Renaming an ingredient touches its recipes.
- If you add something to a cached part that comes from another record, add that
  record to the key, or touch the parent when it changes.
- Data that only the cached part shows is loaded inside it, not in the controller, so
  that a page from the cache does not load it. The controller loads what the key needs.
- `test/integration/fragment_caching_test.rb` checks each change above, that no token or
  button is stored, and that a cached list does not load what it does not show.

## What not to cache

- Anything with the session or `locale` cookie, and everything under `/d/` (sign-in) and
  `/admin`.
- Search results, unless you accept one cache entry per search term.
- Any request that is not `GET` or `HEAD`.

`/sitemap.xml` is the same for everyone, sets no cookie and is kept for 60 seconds
like the pages. On Cloudflare, add it to the second rule. `/feeds.xml` and
`/feeds.atom` set no cookie either, but send `no-cache`: readers and proxies ask
the app each time and get `304 Not Modified` when nothing has changed.

## Check that it works

```bash
curl -sI https://example.org/recipes/some-recipe | grep -iE "cache-control|set-cookie|x-cache-status"
```

Run it twice. The first answer has `X-Cache-Status: MISS` and the second `HIT`,
and neither has `Set-Cookie`. The `Cache-Control` is
`max-age=0, public, s-maxage=60`. Then sign in and repeat with your cookie: you
should see `BYPASS` and a `private` cache-control.
