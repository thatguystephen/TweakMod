# TweakMod

The user's APT source, `https://thatguystephen.github.io/TweakMod/`. Packages
reach `debs/` only through `apelin_package_publish` with release builds, and
only when the user asks.

## Publishing a release: changelog first

Every published version of every package gets a changelog entry in
`depictions/<package id>/depiction.json`:

0. A package with no depiction yet gets one before its release build:
   `perl scripts/changelog.pl init <package id>` (Details from its newest
   control in `debs/`, an empty Changelog tab, the web page); for a first
   release, which is not in `debs/` yet, add `--deb <release build's .deb>`
   to read its control where the build left it, without copying it. In its
   Apelin project set `package.depiction` (`…/depictions/<package id>/`) and
   `package.sileoDepiction` (`…/depiction.json`), so the build names them.
   For a package whose project isn't on this device, say so to the user.
1. Write the version's notes in Markdown, one line per user-visible change,
   from the project's commits since the previous published version. Only what
   the user saw work or what the release really contains; nothing internal
   (diagnostics tooling, coverage records).
2. Show the user the notes, then
   `perl scripts/changelog.pl add <package id> <version> NOTES.md`
   (keep the notes file out of the repository, e.g. in `/var/tmp`), then
   commit and push it.
3. Publish the release build with `apelin_package_publish`.
4. After the Pages workflow runs, `apelin_web_fetch`
   `…/depictions/<package id>/depiction.json` to see the entry is live. The
   workflow warns (`changelog.pl check`) when a published version has none.

For a GitHub Release, `perl scripts/changelog.pl show <package id> <version>`
prints the same notes for `apelin_package_release`.

## Checks

- `perl -c scripts/changelog.pl` and `perl scripts/changelog.pl format <id>`
  after any edit to it or to a depiction. Perl prints locale warnings here;
  `LC_ALL=C` silences them.
- `dpkg-deb` needs `TMPDIR` set to a writable folder
  (`mktemp -d /var/tmp/tm.XXXXXX`) to read a package's control.
