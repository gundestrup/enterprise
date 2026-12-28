# Usage

## Language

The site is in English and Danish. It uses the language your browser asks for
(the first one of the two in the browser's language list), and English if it
asks for neither. The menu shows the current language with its flag; open it to
pick the other one. The site remembers the choice in a cookie for a year and then
ignores the browser's setting. When you are signed in, the choice is also saved
on your account and used on every device you sign in on, until you pick again.

The recipes, categories and other content stay as they were written. The cleanup
e-mails to administrators follow the language of the page that started the
cleanup.

## Who can do what

| Action | Visitor | Member | Administrator |
| ------ | :-----: | :----: | :-----------: |
| Read recipes, categories, ingredients, units and feeds | yes | yes | yes |
| Search recipes | yes | yes | yes |
| Add a recipe; change and delete your own | | yes | yes |
| Change and delete anyone's recipe | | | yes |
| Manage categories, ingredients, units and feeds | | | yes |
| Remove deleted records for good | | | yes |
| Manage users and use the dashboard | | | yes |

## Accounts

- **Sign up** with e-mail, password (at least 12 characters) and a name if you like,
  then follow the link in the confirmation e-mail. An account that is not confirmed within 31
  days is deleted by the next cleanup. Some sites also check with Cloudflare Turnstile that
  you are not a program. An administrator can close sign-up, and can create accounts from the
  user list.
- **When your password or e-mail address changes**, you get an e-mail about it. If it was not
  you, ask for a new password and tell an administrator.
- **Sign in** with **Login** in the top bar. "Remember me" keeps you signed in.
  Without it, the session ends after 30 minutes without activity.
- **Forgot the password:** use the link on the sign-in page. The e-mailed link
  works for 6 hours.
- **Locked account:** 20 wrong passwords lock it for an hour. To get in sooner,
  ask for an unlock e-mail on the sign-in page. The sign-in page does not say that
  the account is locked, because that would tell a stranger that it exists. For the
  same reason the e-mail links answer the same for an address without an account.
- **Too many attempts:** after 10 tries in 3 minutes on the same form, wait a few
  minutes.
- **Your profile** is in the user menu. It lists your recipes, also the deleted
  ones, and **Edit Profile** changes e-mail, name or password. A new e-mail address
  takes effect when you follow the link sent to it.
- **Closing your account** is at the bottom of that form. It is refused while you
  still have recipes, deleted ones included, and for the last administrator.

## Recipes

**Recipes** in the top bar lists them, newest first. **New Recipe** asks for:

- a name (2 to 100 characters, not used by another recipe) and a category;
- optionally kilojoules, calories, fat energy, preparation and work time in
  minutes, whether it can be frozen, and a description. The numbers are whole, from
  0 to 999,999.

The description has a toolbar for bold, italic, headings, lists, quotes, code and
links. Add a picture (JPEG, PNG, WebP or GIF, normally at most 10 MB) by dragging it into
the text, or with the paperclip.

After saving, open **Add ingredient** on the recipe: give a quantity above zero,
a unit and an ingredient. Each ingredient can be on a recipe once; change its
line to use more. If the ingredient or unit is missing, an administrator has to
create it.

## Search

Use the field in the top bar or on the recipe list. A recipe matches when every
word is in its name, description or one of its ingredients, also as part of a
longer word: `kage` finds "Chokoladekage". Case does not matter, also for æ, ø
and å. The result has tabs for the recipes, and for the ingredients and
categories of the recipes shown.

## Ingredients, categories and units

These lists are readable by everyone and changed by administrators. An ingredient
shows its weight, description and the recipes that use it. A category or
ingredient cannot be deleted while a recipe uses it; deleted recipes do not
count. A unit cannot be deleted while any recipe line uses it, deleted recipes
included.
Category names are saved with a capital first letter in each word.

## Feeds

**Feeds** (user menu, or `/feeds`) is a list of web feeds with their links. The
list is also published as `/feeds.xml` (RSS) and `/feeds.atom`. Administrators
add, change, delete and reorder entries. A link must start with `http` or
`https`.

## Deleting and restoring

Deleting a recipe, ingredient, category or unit hides it; it can be restored.
Its name stays taken: to use the name for a new record, restore the old one or
have an administrator remove it for good.

- Restore your own recipes on your profile. If the category or an ingredient of a
  recipe was deleted in the meantime, it is restored together with the recipe.
- A category cannot be removed for good while a deleted recipe belongs to it.
- Administrators use **View Deleted** on each list, where **Restore** brings a
  record back and **Delete Now** removes it for good (recipes, ingredients,
  categories and units).
- Records deleted more than 30 days ago can be removed together from the
  dashboard.

Removing an ingredient from a recipe, and deleting a feed, cannot be undone.

## Display

The buttons to the right in the top bar switch between light, dark and LCARS
themes, and keep the screen from turning off while you cook. The latter needs a
browser with the Screen Wake Lock API, over HTTPS or on `localhost`.

## Administration

**Admin** in the user menu opens the dashboard:

| Card | What it does |
| ---- | ------------ |
| Database Maintenance | Removes old deleted records, unconfirmed accounts and old errors, recounts, or rebuilds web addresses |
| Soft-Deleted Records | Counts and opens the deleted lists |
| User Management | Opens the user list and turns sign-up on or off |
| Units Management | Opens the units |
| API | Makes and revokes the keys that let other programs [read the recipes](API.md) |
| Errors | Opens what went wrong on the site, where in the code and how often; mark an error as resolved when it is fixed |
| Log Files | Shows log sizes and empties the logs. Only there when there are log files, so not in production |

Rebuilding web addresses (slugs) or renaming a record can change its address. Links to
the old address still work: they lead to the new one.

In the user list, **New User** asks for an e-mail address and a name. The new
user gets a link, valid for 6 hours, to choose a password; after that they can
use "Forgot your password?". This needs a working mail server.

In the same list an administrator can give or remove admin rights and delete a
user. When the user has recipes, choose to move them to another user or to delete
them for good. You cannot delete yourself, and the last administrator cannot be
removed.
