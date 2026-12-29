# Installation

## Requirements

| Need | For |
| ---- | --- |
| Ruby 3.4.13 (`.ruby-version`) and Bundler | Everything |
| libvips | Pictures in descriptions |
| A C compiler | Building some gems |
| Node.js | Only the Markdown lint step in `bin/ci` |
| Google Chrome or Chromium | Only the browser tests |

There is no database server: SQLite comes with the `sqlite3` gem. The `sqlite3`
command is only needed for backups and for loading the first data with Kamal. See [Dependencies](DEPENDENCIES.md).

On macOS `brew install vips`; on Debian or Ubuntu
`apt-get install build-essential libvips`.

## Development

```bash
bin/setup
```

It installs the gems, prepares the database, clears logs and temporary files and
starts the server on <http://localhost:3000>. Add `--skip-server` to only set up,
and use `bin/dev` to start the server later. `bin/setup --reset` deletes
everything in the database and adds the [first records](#first-records) again.

No configuration or secret is needed in development. E-mail is not delivered
unless a mail server listens on `localhost:25`.

To change a password in development:

- Signed in: open your profile, choose edit and enter the current and the new
  password.
- Forgotten: `bin/rails db:set_password EMAIL=you@example.com` asks for a new one, of at
  least 12 characters.
- Through the e-mail link: ask for it on the sign-in page and find the line
  `Links in` in `log/development.log`. Do not copy the link from the e-mail itself in
  the log, where it is cut in two.

To develop with the data of the original program, make `storage/original.sqlite` as in
[Moving from MySQL](#moving-from-mysql). Stop the app, remove `storage/development.sqlite3`
with its `-wal` and `-shm` files, and run:

```bash
bin/rails db:import_original
```

The users are the real ones, each with a new random password; set one with
`db:set_password`. The automated tests use made-up data and never read this file.

## First administrator

There is no seeded account. Sign up in the app, then in `bin/rails console` (add
`RAILS_ENV=production` on a server):

```ruby
user = User.find_by!(email: "you@example.com")
user.confirm
user.update!(role: :admin)
```

With Docker, open the console with
`docker exec -it enterprise ./bin/rails console`.

Turn sign-up off on the dashboard if strangers should not register.

## First records

A new database gets a set of categories, ingredients and units, in English or Danish.
`SEED_LANGUAGE` chooses: `en` (the default), `da`, or `none` for an empty site. In
production set it in `.env.local` before the first start; in development put it before
the command:

```bash
SEED_LANGUAGE=da bin/setup
```

The records are ordinary ones that you can rename or delete. There are no recipes, because
a recipe belongs to a user. `bin/rails db:seed` adds the records to a database that was
made without them. It does nothing when there is a category, ingredient, unit or recipe,
deleted ones included, so changing the setting later does not translate anything. The lists are in `db/seeds.yml`.

## Production

### Configuration

All settings are in one file, `.env.local`, which git ignores. Kamal, Docker and the app
itself read it. Make it once:

```bash
cp .env.example .env.local
```

```bash
chmod 600 .env.local
```

Fill it in; the comments explain each setting. Write values without quotes, and avoid
spaces, `#` and `$` in passwords, which the three do not all read the same way. Keep a
copy in a safe place. Environment variables with the same names work too, and win over
the file when the app runs without Docker. The database needs no settings: it is a file
in `storage/`.

| Variable | Purpose | Default |
| -------- | ------- | ------- |
| `SECRET_KEY_BASE` | Signs sessions and e-mailed links | none; required in production |
| `APP_HOST` | Host name in e-mailed links, and the only name the site answers to | `example.com`; every name is accepted when unset |
| `ALLOWED_HOSTS` | More names to answer to, separated by commas, such as `www.example.com` or `.example.com` for all subdomains | |
| `FORCE_SSL` | `true` behind an HTTPS proxy: secure cookies and HSTS. The proxy must redirect plain HTTP | off; on in `.env.example` and with Kamal |
| `DEFAULT_FROM_EMAIL` | Sender of all e-mail | `noreply@example.com` |
| `SMTP_ADDRESS` | Mail server | `localhost:25` |
| `SMTP_PORT` | Mail server port. 465 is encrypted from the start, other ports with STARTTLS when offered | 587 |
| `SMTP_USERNAME`, `SMTP_PASSWORD` | Mail server login, if needed | |
| `TURNSTILE_SITE_KEY`, `TURNSTILE_SECRET_KEY` | [Cloudflare Turnstile](#cloudflare-turnstile) on the sign-up form; on when both are set | |
| `HEALTH_CHECK_API_KEY` | Key for [`/health`](#health-checks), which answers nobody without one | |
| `MAX_UPLOAD_MB` | Largest picture in a description, in whole megabytes. A proxy in front can have a lower limit of its own | 10 |
| `SEED_LANGUAGE` | Language of the [first records](#first-records) of a new database: `en`, `da` or `none` | `en` |
| `IMPORT_FILE` | The file for [moving from the original program](#moving-from-mysql). `FILE=` in the command wins | `storage/original.sqlite` |
| `PORT` | Port the server listens on | 3000 |
| `RAILS_MAX_THREADS` | Threads per server process | 3 |
| `WEB_CONCURRENCY` | Server processes, at most one per core; each has its own memory and list cache | one process |
| `RAILS_LOG_LEVEL` | Log detail | `info` |
| `DATABASE_URL` | Only as a variable, not with Kamal. Overrides `config/database.yml` | |

Set `SECRET_KEY_BASE` to the output of `bin/rails secret`, keep a copy in a safe place
and never commit it. With a new value everyone is signed out and unused e-mail links
stop working; no data is lost.

Set `APP_HOST`, `SMTP_ADDRESS` and `DEFAULT_FROM_EMAIL`, or confirmation and
password e-mails do not arrive.

With `APP_HOST` set, the app refuses requests whose `Host` header is another
name (a bare `403` answer), except `/up`, so a health check may use any
name. A visit by IP address is refused too: add the address to `ALLOWED_HOSTS`
if you need it. Your reverse proxy must pass the original `Host` header.

The proxy must also pass the visitor's address in `X-Forwarded-For`. The app allows 10
sign-ins, sign-ups or account e-mails in 3 minutes from one address, and 10 account e-mails
a day, and would otherwise count all visitors as one. Rails trusts proxies on private addresses. Behind Cloudflare's
proxy the app sees Cloudflare's address, unless the proxy after it passes on the
visitor's from `CF-Connecting-IP`. The lines `Started GET ... for <address>` in the log
show what the app sees.

### E-mail

The app sends confirmation, password and cleanup e-mails through the mail server in
the `SMTP_` variables. A proxy in front of the site, such as Cloudflare, only handles
web traffic and does not matter for this. Use a mail service: mail sent straight from
a home connection is often refused.

With Cloudflare Email Service (beta in December 2026; the domain must use Cloudflare's
DNS):

1. In the Cloudflare dashboard, under *Compute > Email Service > Email Sending*, choose
   *Onboard Domain*. It adds the SPF and DKIM records on `cf-bounce` names and leaves
   an existing DMARC record alone.
2. On the free plan, add and verify every address that is to get mail. Mail to anybody
   else needs the Workers Paid plan, so open sign-up needs it too.
3. Create an API token with only the *Email Sending: Edit* permission. It can send from
   every domain set up in the account, so treat it as a password.
4. Fill in `.env.local`, with the token as `SMTP_PASSWORD`:

   ```text
   DEFAULT_FROM_EMAIL=noreply@your.domain
   SMTP_ADDRESS=smtp.mx.cloudflare.net
   SMTP_PORT=465
   SMTP_USERNAME=api_token
   ```

5. Deploy or restart, ask for a new password on the site and check that the e-mail arrives.

For another service, use its address, port and login, and add the SPF and DKIM records
it gives you to the DNS. Replies need an MX record, which sending does not.

The site sends at most 100 password, confirmation and unlock e-mails a day, and 10 a day to
requests from one address. This keeps programs from using up your mail quota. When the limit
is reached, nobody can ask for one until the day has passed or the app is restarted.

### Cloudflare Turnstile

Optional. It tells people from programs on the sign-up form, and is only of use when sign-up
is open. It needs no Cloudflare proxy in front of the site.

1. In the Cloudflare dashboard, add a Turnstile widget for the domain in `APP_HOST`, and any
   in `ALLOWED_HOSTS` that show the site.
2. Put its two keys in `.env.local` as `TURNSTILE_SITE_KEY` and `TURNSTILE_SECRET_KEY`.
3. Deploy or restart.

Cloudflare then receives the visitor's IP address and browser details when the sign-up form
is used; the form says so. No account is created while Cloudflare cannot be asked, or when its
answer is for another form or domain.

Without keys the form still has a hidden field that catches programs, and sign-ups are
limited to 5 an hour from one address and 100 a day in all.

### Docker

The image runs as an unprivileged user and prepares the database when it starts.
The database and uploads are in `/rails/storage`: **mount a volume there, or they
are lost with the container.**

```bash
docker build -t enterprise .
```

```bash
docker run -d --name enterprise --restart unless-stopped -p 3000:3000 --env-file .env.local -v enterprise_storage:/rails/storage enterprise
```

After a change in `.env.local`, remove the container (`docker rm -f enterprise`) and run
it again; the data is in the volume. For HTTPS, put a proxy that terminates TLS in front,
and otherwise set `FORCE_SSL=false`. The image leaves out your local `storage/`.

### Kamal

`bin/kamal deploy` builds the image on your machine and updates the server without
downtime. The server needs Docker, a user that may run it (`deploy`), your SSH key and
a reverse proxy that handles HTTPS. The commands below use the default names; change
them if you set `SERVICE`, `SERVER_USER` or `KAMAL_SSH_KEY` in `.env.local`.

Prepare once:

1. Fill in [`.env.local`](#configuration), with the Kamal part. `APP_HOST` is the name
   the site answers to; use a test name until the real one moves. Without `SERVER`
   nothing is deployed.
2. `SECRET_KEY_BASE` in `.env.local` must be set, and Docker must be running.
3. To start with the data on your machine, load it now, before the first deploy
   (replace `<server>`). It refuses if the server already has a database:

   ```bash
   bin/rails db:dump TO=storage/dumps/first.sqlite3
   ```

   ```bash
   sqlite3 storage/dumps/first.sqlite3 "UPDATE ar_internal_metadata SET value = 'production' WHERE key = 'environment'"
   ```

   ```bash
   ssh -i ~/.ssh/id_ed25519 deploy@<server> 'docker run --rm -i -v enterprise_storage:/s busybox sh -ec "test ! -s /s/production.sqlite3 || { echo A database is already there. Nothing changed. >&2; exit 1; }; cat > /s/production.sqlite3; chmod 600 /s/production.sqlite3; chown -R 1000:1000 /s"' < storage/dumps/first.sqlite3
   ```

4. Run `bin/kamal setup`, then point the reverse proxy for the hostname at the
   server.

After that, commit and run:

```bash
bin/kamal deploy
```

- Kamal builds the last commit, not uncommitted work.
- Before each deploy and rollback, `.kamal/hooks/pre-deploy` copies the database to
  `storage/backups` on the server (the newest 20 are kept). The new version then
  migrates it. **The data on your machine is never sent by a deploy.**
- The old version keeps running until `/up` answers in the new one. Both use the
  database for a few seconds, so remove a column one deploy after the code stops
  using it.
- `bin/kamal app containers` lists the versions and `bin/kamal rollback <version>`
  goes back. It changes the code, not the data; for the data see
  [Restore with Kamal](#restore-with-kamal).
- `bin/kamal logs`, `bin/kamal console` and `bin/kamal cleanup` (old deleted
  records) work on the running app.

### Behind Caddy

Put Caddy and the container on one Docker network and do not publish port 3000.
Run the container with `--network web` instead of `-p 3000:3000`, with
`FORCE_SSL=true` and `APP_HOST=your.domain` in `.env.local`. Caddy does TLS, HTTP/2, HTTP/3 and
compression; the app speaks plain HTTP/1.1 to it.

```text
your.domain {
    encode zstd gzip
    reverse_proxy enterprise:3000 {
        health_uri /up
    }
}
```

Caddy passes the original `Host` header, which the `APP_HOST` rule needs, and
redirects plain HTTP to HTTPS, which the app leaves to it. This block follows Caddy's
documented defaults and was not run here. Standard Caddy has no page cache, so
[Caching](CACHING.md) has no effect until Caddy is built with a cache module.

### Without Docker

```bash
bundle config set --local without "development test"
```

```bash
bundle install
```

```bash
RAILS_ENV=production bin/rails db:prepare assets:precompile
```

```bash
RAILS_ENV=production bin/rails server
```

The app reads `.env.local` when it starts in production. It does not build assets then. Run one application server on one
machine, because the database is a file.

### Health checks

- `/up` answers 200 when the app has started. It needs no key; Kamal uses it,
  and so does the image's own health check, which `docker ps` shows as `healthy`.
- `/health` also reads the database, tries the cache and checks that the storage folder can be
  written to. It answers 200 when all of it works and 503 when something fails, so a monitor
  only has to look at the status. The reason for a failure is in the log.

`/health` is for a monitor that sends `HEALTH_CHECK_API_KEY` in the `X-API-Key` header; anyone
else gets 401. Make a key of your own for each site, with `openssl rand -hex 32`, put it in
`.env.local` and deploy or restart. To try it, without the key ending up in the shell's history:

```bash
read -rs KEY && curl -H "X-API-Key: $KEY" https://recipes.example.com/health
```

The answer names the version and each part:

```json
{"status":"ok","version":"1.2.0","database":"ok","cache":"ok","storage":"ok"}
```

### Logs

In production the app logs to standard output, so read the log with
`bin/kamal logs`, `docker logs enterprise` or your service manager. No `log/production.log` is
written, and its size on the dashboard stays empty.

### Errors

Errors are kept and shown to administrators at `/red`, or **Admin → View Errors**. It needs
no settings and no second password. An error is stored with its page address, form values,
the visitor's IP address and browser; passwords, tokens, keys and e-mail addresses are left out.
Pages that do not exist are not counted as errors.

They are in `storage/production_errors.sqlite3`, apart from the recipes, so `db:backup` and
`db:dump` do not copy them. A copy of the whole `storage/` folder does. To start afresh, stop
the app, delete the file and start the app.

The pages load scripts and icons from cdn.jsdelivr.net. More, such as an e-mail for each new
error, can be turned on in `config/initializers/rails_error_dashboard.rb`.

### Scheduled cleanup

The cleanup permanently removes records deleted more than 30 days ago, accounts not
confirmed within 31 days and errors not seen for 90 days, and updates the statistics SQLite uses to choose indexes. Nothing
runs it by itself. It is a button on the dashboard, and a command for the host's scheduler:

```bash
bin/rails maintenance:cleanup_old_deletions
```

With Docker: `docker exec enterprise ./bin/rails maintenance:cleanup_old_deletions`.
With Kamal: `bin/kamal cleanup` from your machine, or every night from the server's crontab
(`crontab -e`), where `enterprise` is your `SERVICE`:

```text
30 3 * * * docker exec $(docker ps -qf label=service=enterprise -f label=role=web | head -1) bin/rails maintenance:cleanup_old_deletions
```

A server without cron (`crontab: command not found`) can use a systemd timer of the deploy
user instead. Create two files in `~/.config/systemd/user/` on the server. In a unit file, `$`
is written `$$`.

`enterprise-cleanup.service`:

```ini
[Unit]
Description=Enterprise cleanup

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'docker exec $$(docker ps -qf label=service=enterprise -f label=role=web | head -1) bin/rails maintenance:cleanup_old_deletions'
```

`enterprise-cleanup.timer`:

```ini
[Unit]
Description=Enterprise cleanup every night

[Timer]
OnCalendar=*-*-* 03:30:00
Persistent=true

[Install]
WantedBy=timers.target
```

Then turn it on, run it once and read what it did. The first command lets the timer run when
nobody is logged in:

```bash
loginctl enable-linger
systemctl --user daemon-reload
systemctl --user enable --now enterprise-cleanup.timer
systemctl --user start enterprise-cleanup.service
journalctl --user -u enterprise-cleanup.service
```

## Maintenance

| Task | Command |
| ---- | ------- |
| Recalculate counters | `bin/rails maintenance:update_counters` |
| Remove old deleted records, unconfirmed accounts and old errors, update SQLite's statistics | `bin/rails maintenance:cleanup_old_deletions` |
| Regenerate slugs | `bin/rails maintenance:regenerate_slugs:all` |
| Rebuild the search index | `bin/rails runner Recipe.reindex_all` |
| Set a user's password | `bin/rails db:set_password EMAIL=you@example.com` |

The first three are also on the dashboard at `/admin`. The dashboard cleanup also
e-mails every administrator.

With Kamal, run a command from the table as
`bin/kamal app exec --reuse "bin/rails maintenance:update_counters"`. For
`db:set_password`, which asks for the password, add `--interactive`.

## Backup and restore

With Kamal, the copies made before each deploy are on the server itself. They undo
a bad deploy, not a lost disk. Also schedule a backup of the volume to another machine.

SQLite files and uploads are in `storage/`. Do not copy the database file while
the app runs; use SQLite's own command, then copy the rest of `storage/`:

```bash
sqlite3 storage/production.sqlite3 ".backup backup.sqlite3"
```

With Docker, make the backup inside the container, then copy it and the uploads
out:

```bash
docker exec enterprise sqlite3 storage/production.sqlite3 ".backup storage/backup.sqlite3"
```

```bash
docker cp enterprise:/rails/storage ./enterprise-backup
```

In that copy, `backup.sqlite3` is the database to keep; the other folders are the
uploads.

To restore, stop the app, put the backup back as `storage/production.sqlite3`,
remove any `production.sqlite3-wal` and `-shm` files and start the app. With Docker, `storage/`
is the volume at `/rails/storage`.

### Restore with Kamal

Everything entered since the backup is lost from the site, so choose the newest
backup that is good. List the backups and the versions of the app:

```bash
bin/kamal server exec "docker run --rm -v enterprise_storage:/s busybox ls -l /s/backups"
```

```bash
bin/kamal app containers
```

1. If a new version caused the problem, go back first with
   `bin/kamal rollback <version>`. Otherwise the new version migrates the restored
   database again when it starts.
2. Stop the app. The site is down until step 4:

   ```bash
   bin/kamal app stop
   ```

3. Put the backup in place (replace `<backup>` with the file name). The current
   database is moved to `before-restore` in the volume. If that folder exists or the
   backup is missing, nothing is changed:

   ```bash
   bin/kamal server exec 'docker run --rm -v enterprise_storage:/s busybox sh -ec "test -s /s/backups/<backup>; mkdir /s/before-restore; mv /s/production.sqlite3* /s/before-restore/; cp /s/backups/<backup> /s/production.sqlite3; chmod 600 /s/production.sqlite3; chown -R 1000:1000 /s/production.sqlite3 /s/before-restore"'
   ```

4. Start the version that was running. Name it, because Kamal otherwise looks for
   the version of your last commit:

   ```bash
   bin/kamal app start --version <version>
   ```

5. Check the site. Then delete `before-restore`, or the next restore will refuse:

   ```bash
   bin/kamal server exec "docker run --rm -v enterprise_storage:/s busybox rm -r /s/before-restore"
   ```

To use a database file from another machine, such as a downloaded backup, first
copy it in, then follow the steps with `restore.sqlite3` as `<backup>`:

```bash
ssh -i ~/.ssh/id_ed25519 deploy@<server> 'docker run --rm -i -v enterprise_storage:/s busybox sh -ec "mkdir -p /s/backups; cat > /s/backups/restore.sqlite3; chmod 600 /s/backups/restore.sqlite3; chown -R 1000:1000 /s/backups"' < backup.db
```

These copies hold the database only. Uploaded files are separate files in the same
volume.

## Dumps of the data

```bash
bin/rails db:dump
```

copies the whole database to `storage/dumps/` (`TO=path` chooses the file). SQLite
makes the copy, so it is consistent while the app runs, and only you can read it.
**It holds real users, e-mail addresses and password hashes: keep it out of git
and do not send it around.** `storage/` is not in git.

With Kamal, load the first data as in [Kamal](#kamal), and replace existing data as
in [Restore with Kamal](#restore-with-kamal).

To move the data to another production server, stop the app there, copy the file to
the volume as `storage/production.sqlite3`, remove any `-wal` and `-shm` files
next to it and start the app, as in "Backup and restore". Run
`docker exec enterprise ./bin/rails db:migrate` if the code is newer than the dump.
The users keep their passwords.

## Upgrading

1. Read the deploy notes in the [changelog](../CHANGELOG.md).
2. Back up.
3. Get the new code, then `bundle install`.
4. `RAILS_ENV=production bin/rails db:migrate assets:precompile`
5. Restart the server.

With Kamal, commit and run `bin/kamal deploy`; it does steps 2 to 5. With plain
Docker, build the new image and replace the container; the volume stays.

## Moving from MySQL

For anyone who ran the original program (Rails 2). Copy its MySQL database to a SQLite
file with [DBeaver](https://dbeaver.io/), which is free, and import that file. Other
versions of the database are refused.

### 1. Copy the database to a file

1. Stop the old program and back up its database.
2. Make an empty file in `storage/` of a checkout, which git and the Docker image leave out:

   ```bash
   touch storage/original.sqlite
   ```

3. In DBeaver, make a connection to the MySQL database, and one of the type SQLite with
   that file as its path.
4. Select all tables of the MySQL database, right-click and choose **Export Data**.
5. Choose **Database** as the target, and the SQLite connection as the **Target container**.
   Every table must say **Create** under Mapping. Keep the names of tables and columns.
6. Finish, and disconnect the SQLite connection.

The file holds e-mail addresses and old password hashes: keep it private. If it is somewhere
else, set `IMPORT_FILE` in [`.env.local`](#configuration), such as `~/Downloads/old.sqlite`.

### 2. Import the file

The import makes the new database if there is none, and refuses one
that already has recipes or other content. The file is only read. See first what would happen:

```bash
RAILS_ENV=production bin/rails db:import_original DRY_RUN=1
```

Then import:

```bash
RAILS_ENV=production bin/rails db:import_original
```

Users, recipes, ingredients, food categories, units and feeds are imported. Compare the
counts with DBeaver and read the notes below them:

- **Not imported**: tables the program no longer has, such as movies and programs.
- **Old amounts added to the text**: a recipe now has one line per ingredient, with one
  number. Where the old one had "1-2", or the same ingredient twice, the line has the lowest
  number, or the sum of the lines in the first unit, and the old amounts are at the end
  of the recipe's text.
- **Skipped an ingredient**: the old line pointed to something that no longer exists.
- Names that today's rules would refuse are kept; the rules apply when you edit them.

The old program did not record who wrote a recipe, so all of them go to its first
administrator, or to `OWNER=you@example.com`. Its passwords cannot be carried over:
people choose a new one with **Forgot your password?**, or you set it with
`bin/rails db:set_password EMAIL=you@example.com`. Accounts that were disabled stay locked out.

### 3. Put it on the server

Without Kamal, put `storage/production.sqlite3` in `storage/` on the server. With Kamal, follow
step 3 of [Kamal](#kamal), with `RAILS_ENV=production` before `bin/rails db:dump`. Keep the MySQL
database and the file until you have checked the result.
