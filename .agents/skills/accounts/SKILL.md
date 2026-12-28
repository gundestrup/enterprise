---
name: accounts
description: Work on users and sign-in in this app - Devise 5 (sign-up, confirmation, password reset, lockout, session timeout), roles and who may do what, the last administrator, opening and closing sign-up, API keys, deleting users and their recipes, account e-mails and the user's saved language. Use when changing authentication, authorization, registration, user pages, the User model or mail delivery, or when someone cannot sign in or gets no e-mail.
---

# Accounts

## How it is set up

- Devise modules are listed at the end of `app/models/user.rb`: also `confirmable`,
  `lockable`, `timeoutable` and `trackable`. Settings that `config/initializers/devise.rb`
  leaves commented out have Devise's defaults: 20 wrong passwords lock the account, 30
  minutes without a request end the session, and an unconfirmed address cannot sign in.
- Its pages are under `/d/users/...` (`path_prefix: "d"`), because `/users` is the
  administrator's list. Use the route helpers.
- Views are in `app/views/devise`. The e-mails and the texts come from the
  `devise-i18n` gem; do not copy its mailer views into the app.
- Only registration has a controller of our own,
  `app/controllers/users/registrations_controller.rb`.

## Who may do what

There is no Pundit. `User#role` is `standard` or `admin`.

| Check | Means |
| ----- | ----- |
| `authenticate_user!` | Signed in |
| `authorize_admin` | Administrator; asks a visitor to sign in first |
| `authorize_owner_or_admin(recipe)` | The recipe's owner or an administrator |
| `current_user_admin?` | For showing or hiding a button. Never the only check |

In the API (`app/controllers/api`), `authenticate_key` takes the place of the first row and
`current_user` is the owner of the `ApiKey`. Nothing there redirects or uses a session. A new
action that changes data must check the owner's rights and gets its own tests.

`before_action` runs in the order written: load the record before a check that needs it.
Every action that changes data needs a row in
`test/integration/access_control_test.rb`, which also checks that a refused request
changed nothing.

## Rules to keep

- There is always one administrator. Check `last_admin?` before taking the role away
  or deleting the user.
- A user with recipes cannot be deleted, and deleted recipes count too, because they can
  be restored: ask `Recipe.unscoped`. `Users::DeletionService` moves or removes them
  first; use it, not `user.destroy`.
- `SiteSetting.allow_signups?` closes both the sign-up page and its form.
- Sign-up is guarded in `Users::RegistrationsController`: a hidden `website` field,
  `Turnstile` (only with both keys) and two rate limits, the site-wide one last.
- `User.delete_unconfirmed` runs with the cleanup. A disabled account (`disabled_at`) is
  kept by it and cannot sign in.
- `UsersController#create` never shows or mails a password. The new user chooses one
  through the reset link.
- Never permit `role` from a form. `make_admin` and `remove_admin` are separate actions.
- A new Devise field needs `configure_permitted_parameters` in `ApplicationController`.
- A secret or token in a parameter must be covered by
  `config/initializers/filter_parameter_logging.rb`.

- `config.paranoid` is on: a visitor must not learn whether an address has an account.
  Keep messages the same for both. The sign-up form is the exception: it says when an
  address is taken.
- `rate_limit` in `ApplicationController` covers `create` in every Devise controller, per
  `request.remote_ip`. It counts in the cache, which the test environment does not have:
  see `counting_requests` in `test/test_helper.rb`. Two more limits, per day, cover the
  password, confirmation and unlock e-mails together (`scope: "account-emails"`).
- A new password has 12 characters to 72 bytes, because bcrypt ignores the rest. Older,
  shorter passwords keep working.
- Devise mails the user when the password or address changes. `db:set_password` does not.
- Uploads from the text editor go through Rails' own controller. Its sign-in check is in
  `config/initializers/active_storage.rb`.

## Pitfalls

- A signed-out request from inside a Turbo Frame gets the sign-in page, which has no such
  frame. `devise/sessions/new.html.erb` handles that; keep it when you change the view.
- Devise runs before other filters, so the language is set in `process_action`
  (`BrowserLocale`), not in a `before_action`.
- Mail uses `deliver_later` on the in-memory queue, which a restart empties.

## Someone cannot sign in

Read-only checks first, in `bin/rails console`:

```ruby
user = User.find_by(email: "you@example.com")
user&.slice(:confirmed_at, :disabled_at, :locked_at, :failed_attempts, :role)
```

`user.confirm` and `user.unlock_access!` solve the first two.
`bin/rails db:set_password EMAIL=you@example.com` asks for a new password on the
terminal; the user must run it, so that the password is not typed by an agent. On the
server these change real data: ask first.

No e-mail: see [E-mail](../../../docs/INSTALLATION.md#e-mail). In development nothing is
delivered; look for `Links in` in `log/development.log`.

## Check

```bash
bin/rails test test/integration/authentication_test.rb test/integration/access_control_test.rb test/controllers/users_controller_test.rb test/services/users
```

```bash
bin/rails test test/system/accounts_test.rb test/system/messages_test.rb
```
