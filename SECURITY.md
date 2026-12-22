# Security

## Supported versions

Fixes go into the newest release on [pub.dev](https://pub.dev/packages/dynamic_localization).
Older versions do not get patches; the package is below 1.0 and has no dependencies, so moving to
the newest version is the fix.

## What counts

The package takes texts an app downloaded while it runs and puts them on the screen after checking
them. The texts come from outside the app, so these are security problems here:

- a message that passes the checks of `update` and then makes `t` throw, or leaves it running
  without end, when a page is built;
- a message, key or locale that makes `update` or the constructor use time or memory out of
  proportion to the size of what was passed in;
- a saved file that makes a `Localizer` with a store throw on start, where the docs say a store
  that cannot be read counts as empty;
- a locale, key or version that makes `FileUpdateStore` write outside the file it was given and
  its temporary neighbour.

These are not, because the package says so and the app decides:

- **Who may send texts.** The package downloads nothing. Whoever can put a map into `update` can
  change what the app says, within the arguments the fallback locale allows. Fetch updates over a
  connection and from a server you trust.
- **What happens to the text afterwards.** `t` returns plain text with the arguments filled in as
  they are. It does not escape anything for HTML, SQL or a shell; a widget that shows text needs
  no escaping, a web view does.
- **Saved updates are not encrypted.** `FileUpdateStore` writes plain JSON into the file the app
  names. Translations are rarely secret; if yours are, write your own `UpdateStore`.

A wrong plural or ordinal form, a fallback that picks the wrong locale or an update that is
rejected without a reason is a bug. Please use the bug report form for those.

## Reporting

Please do not put the details in a public issue.

1. If the repository shows **Report a vulnerability** under the *Security* tab, use it. The report
   is private.
2. Otherwise open an issue titled "Security report" with no details. You get an answer there with a
   private way to send them.

Please include the package version, the message or the saved file that shows the problem, and the
calls you made. You can expect a first answer within a week. A confirmed problem is fixed in a new
release, and the changelog entry names the reporter if they want that.
