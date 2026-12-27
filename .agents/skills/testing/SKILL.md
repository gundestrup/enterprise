---
name: testing
description: Write, run and debug tests in this app - Minitest with TestFactory, controller and integration tests, and browser tests with Capybara, Selenium and headless Chrome. Use when adding a test, choosing where it belongs, when a test fails or passes only sometimes, when a browser test cannot find a button or message or reports a console error, or when running the CI checks.
---

# Testing

The rules are in [AGENTS.md](../../../AGENTS.md#testing) and
[CONTRIBUTING.md](../../../CONTRIBUTING.md#tests). This is how to follow them.

## Where a test goes

| You changed | Test in |
| ----------- | ------- |
| A validation, callback or service | `test/models`, `test/services` |
| What an action shows or stores | `test/controllers/<name>_controller_test.rb` |
| Who may do something | A row in `test/integration/access_control_test.rb` |
| An inline form | A row in `test/integration/inline_forms_test.rb` |
| A cached part or public page | `test/integration/fragment_caching_test.rb`, `public_caching_test.rb` |
| A button, link or message | A click in `test/system` |
| A text | Nothing: `test/i18n_test.rb` checks both languages |

## Helpers

- `create_user`, `create_recipe` and `create_category` take attributes and make unique
  names. Create the rest directly: `Unit.create!(name: "gram")`,
  `Ingredient.create!(name: "Leek")`.
- A user must have `confirmed_at: Time.current` to sign in.
- `sign_in_admin` works in both kinds of test. For another user, use `sign_in user` in
  integration tests and `sign_in_as user` in browser tests.
- `assert_redirected_with path, notice: "..."` follows the redirect and checks the message
  on the page.
- `headers: TURBO_STREAM` sends the request as Turbo does.
- Texts in assertions are the English ones.

```ruby
test "an admin renames a category" do
  sign_in_admin
  category = create_category(name: "Soups")

  patch category_path(category), params: { category: { name: "Stews" } }

  assert_redirected_with category_path(category.reload), notice: "Category was successfully updated."
  assert_equal "Stews", category.name
end
```

Use `category.reload` for the path: a new name gives a new slug.

## Browser tests

- Icon buttons are found by their `aria-label`: `click_button "Delete Stews category"`.
- `accept_confirm { click_button "..." }` for a button that asks first.
- Check the message with `assert_flash` **before** you look in the database or call
  `visit`. The click returns before the server has answered. Messages disappear after
  five seconds.
- Use `assert_no_selector`, not `assert_not has_selector?`, which does not wait.
  Never `sleep`.
- A test fails on any error in the browser console, except the 422 of an invalid form.
  Read the message: it is often a blocked script, a missing file or a wrong frame.
- Limit a click with `within "#new_category"` when two buttons have the same name.
- Follow one browser with `PARALLEL_WORKERS=1`. Failed tests leave a picture in
  `tmp/screenshots`.

## Pitfalls

- The test environment has no cache and no CSRF check. The caching tests turn them on
  and back off; copy their `setup` and `teardown`.
- `reload` finds deleted records too, so check `deleted?`, or
  `Model.unscoped.exists?(id)` after a permanent delete.
- Tests run in parallel processes, each with its own database. Anything else that is
  shared, such as a file, needs a name of its own.
- `bin/rails test` leaves out `test/system`.

## Run

```bash
bin/rails test test/controllers/recipes_controller_test.rb:31
```

```bash
bin/rails test:system
```

```bash
bin/ci
```

Before you say that work is done, run `bin/rails test` and `bin/rubocop`, and the browser
tests of the pages you changed.
