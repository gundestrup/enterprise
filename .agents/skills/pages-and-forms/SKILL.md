---
name: pages-and-forms
description: Build or change what users see in this app - controllers, views, forms, inline editing with Turbo Frames, flash messages, buttons, Lucide icons, Pagy pagination, Alpine and Stimulus behaviour under the Content Security Policy, the Trix editor, Bulma styling with three themes, and English and Danish texts (i18n). Use when adding or changing a page, action, button, link, form, list, message, menu, script, style or translation.
---

# Pages and forms

Read [Rendering](../../../docs/ARCHITECTURE.md#rendering-and-client-behaviour) and
[Translations](../../../CONTRIBUTING.md#translations) first. The generic `turbo`,
`stimulus`, `alpine-js` and `bulma` skills explain the libraries; where they differ
from this page, follow this page.

## Controller

Copy `CategoriesController` (admin only) or `RecipesController` (owner or admin).

| Situation | Answer with |
| --------- | ----------- |
| Saved | `redirect_to ..., notice: default_flash_message(:create, Category)`; add `status: :see_other` after `PATCH` and `DELETE` |
| Invalid | `render_invalid :new, @category` (422 and a message) |
| Deleted from a list | `redirect_back_or_to` |
| Deleted from its own page or a list | `redirect_after_delete @recipe, fallback: recipes_path` |
| Restored, or removed for good | `restore_record` and `permanently_delete_record` (`SoftDeleteActions`) |
| Not allowed | `deny_access` |

- Set who may use **every** action with `authenticate_user!`, `authorize_admin` or
  `authorize_owner_or_admin`, and add a row to
  `test/integration/access_control_test.rb` when it changes data.
- `default_flash_message` looks for `flash.<model>.<action>.notice` or `.alert`, then
  for `flash.defaults`. Add a key only when the default sentence is wrong.
- Mark a new list or show page with `cache_publicly` only after reading
  [page-caching](../page-caching/SKILL.md).

## Lists (Pagy 43)

```ruby
@categories = paginate_collection(Category.search(params[:search]))
```

```erb
<%= render "shared/pagination", pagy: @pagy, item_name: "category" %>
```

- `item_name` is a key under `common.items`, with `one` and `other` in both languages.
- Two lists on one page: call `pagy(:offset, scope, limit: 10, page_key: "other_page")`
  for the second, as `RecipesController#search` does.
- Most examples online are for older versions. `items: 12` is ignored without an error
  (use `limit:`), `pagy_nav` and `pagy_bulma_nav` are gone (use
  `pagy.series_nav(:bulma)`), and `Pagy::DEFAULT` is frozen (use `Pagy::OPTIONS`).
- Preload what a row shows: `includes(...)`, and `with_rich_text_description` for a
  description. Not what only a cached part shows ([page-caching](../page-caching/SKILL.md)).

## Buttons and icons

- `action_button(:edit, path)` is a link. With `method: :delete` it is a form, which
  every change of data needs. Actions and icons are in `ApplicationHelper::BUTTON_ACTIONS`;
  a new one also needs `buttons.<action>.label` and `.tooltip` in both languages.
- Ask before a delete with `confirm:`, which becomes `data-turbo-confirm`.
- An icon button in a list needs a `tooltip:` with the record's name. It is also the
  `aria-label` that the browser tests click. `EveryControlTest` fails on a control
  without a name or tooltip.
- `lucide_icon('tag', class: 'icon-sm')`: a name that does not exist raises
  `ArgumentError`. Look for one with
  `bin/rails runner 'puts LucideRails::IconProvider.memory.keys.grep(/arrow/)'`.

## Inline forms (Turbo Frames)

Categories, units, feeds and ingredient rows are edited in the list. A form needs all
of these:

1. An empty `turbo_frame_tag 'new_category'` in the list, and a button with
   `data: { turbo_frame: 'new_category' }`.
2. The same frame around the content of `new.html.erb`.
3. `data: { turbo_frame: "_top" }` on the form and on Cancel, so that success loads the
   whole page and shows the message.
4. `new.turbo_stream.erb`, which replaces the frame when the form is invalid.
5. A row in `test/integration/inline_forms_test.rb`.

"Content missing" on the page means that the answer had no frame with that id.

## Scripts

- The Content Security Policy blocks inline scripts and `onclick`. There is no
  `'unsafe-eval'`: Alpine is its CSP build, so an attribute can read and set the
  component's own data, but cannot reach `window`, `localStorage` or `setTimeout`.
- Menus, tabs and toggles: an inline `x-data="{ open: false }"`. Close menus with
  `x-on:turbo:before-cache.document`, or Turbo shows them open when going back.
- Needs a browser global: a component in `app/javascript/components.js`.
- Uses a browser API or loads a library: a Stimulus controller in
  `app/javascript/controllers`, which is registered by its file name.
- A script has no text of its own. Pass it from the view in a `data-` attribute.
- Add a library with `bin/importmap pin <package>`; there is no Node build.

## Rich text

`has_rich_text :description` in the model and `render "shared/description_field", f: f` in
the form. Its `rich-text` controller loads the editor. The allowed picture types and size
(`MAX_UPLOAD_MB`) are in `PictureUploads`, which the editor and the server both use. Use `to_plain_text` for a summary.

## Style

Bulma classes first, then `app/assets/stylesheets/application.css`. Use Bulma's
CSS variables, not fixed colours, and look at the page in all three themes: light, dark
and LCARS.

## Texts

1. Use `t(".key")` in a view. Inside a block given to `render layout:` write the full
   key.
2. Add it to the English **and** the Danish file: `app.*.yml`, `flash_messages.*.yml`
   or `models.*.yml`.
3. Run `bundle exec i18n-tasks normalize`, then `bin/rails test test/i18n_test.rb`.

A key built at run time, such as `t("buttons.#{action}.label")`, looks unused to the
test: add its pattern to `ignore_unused` in `config/i18n-tasks.yml`. Give a page
its `<title>` with `page_title`.

## Check

`bin/rails test`, then click it in a browser test ([testing](../testing/SKILL.md)).
