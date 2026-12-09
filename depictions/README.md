# Depictions

Optional, one folder per package id: `index.html` (the web depiction),
`depiction.json` (the native depiction Irisin shows), `icon.png` and
`banner.png`. They are published at
`<source>/depictions/<package id>/…`.

## Changelog

A package's changelog lives in its `depiction.json`, as a **Changelog** tab:
for each version, newest first, a `DepictionSubheaderView` titled
`<version> · <date>` and a `DepictionMarkdownView` with its notes. Sileo and
Irisin fetch it when the package's page opens, so new notes need no rebuild.

Add each version's notes when its release build is published:

```sh
perl scripts/changelog.pl init <package id>                      # a package's first depiction
perl scripts/changelog.pl init <package id> --deb <release.deb>  # …before its first release is in debs/
perl scripts/changelog.pl add <package id> <version> notes.md   # or - for stdin
perl scripts/changelog.pl show <package id> [<version>]          # print the notes
perl scripts/changelog.pl list <package id>                      # versions and dates
perl scripts/changelog.pl format <package id>                    # check a hand edit
```

`init` starts a package's depiction (description, version, requirements,
author, an empty Changelog tab and `index.html`) from its newest control in
`debs/`; for a first release, not in `debs/` until it is published, `--deb`
reads the control of its release build where Apelin left it, copying
nothing. `add` puts the entry at the top, sets the Details tab's
**Version** and **Updated** rows, and refuses a version already listed or
older than the newest. On every push, `scripts/update-repository.sh` runs
`changelog.pl check`: a depiction a package manager would not draw fails the
build, a published version without an entry is a warning on the run, and a
package with no depiction is a notice.

## Web depiction

`index.html` draws `depiction.json` with the shared `depiction.js` and
`depiction.css`, so the web page and the native page always match. `init`
writes it for a new package.

A package shows these pages only when its control names them: in its
Apelin project, `package.depiction` (`…/depictions/<package id>/`) and
`package.sileoDepiction` (`…/depictions/<package id>/depiction.json`).
