# Changelog

Each release's section is used for its GitHub release notes (`.github/workflows/release.yml`), so keep the heading as `## <version>`.

## 3.2.2

- Lyrics: a remix uploaded by the remixer ("Kendrick Lamar, SZA - All The Stars (Fletz Remix)" by Fletz) is no longer read as "artist All The Stars (Fletz Remix)". The remixer's name inside the brackets was mistaken for the artist, so the original song was never searched and the remix got no lyrics.

## 3.2.1

- Lyrics: another artist's song with the same title and length (a cover, for example) is no longer taken as a confident match. It is still used when nothing better exists, but the other providers are now asked too, so a real match for the playing artist wins.
- Visualizer: the Circle section is gone. Its settings (bend into a circle, size, fill) are now in Style, and show only for Bars, Wave and Blocks, the styles that can be a ring. A saved circle setting no longer changes the bar count of the other styles, and the settings preview now shows the ring.
- Settings, Card: the Align for the lyrics and the visualizer (and the card panel's color) now wait for Apply like every other setting, instead of changing the widget right away.
- Visualizer: back to the original look. **Cover color strength** starts at 0 % again (the cover's own colors; raise it for more vivid ones), and the bars under Sparkles and Gravity sparks are faint again. Sparks still fire on every beat.

## 3.2.0

- New setting **Click through when hidden** (General, Hide and pause, on by default): while the widget is hidden (nothing playing, faded after a pause, or a window covers it) it no longer answers the pointer, so you cannot press the seek bar or the buttons by accident.
- New **About** page in the settings: the version, what is new, links, and a button that checks GitHub for a newer release (only when you press it).
- The Card page has a clearer layout. Its 13 groups are in three tabs (Layout, Parts, Hover and panel), one group open at a time, and each part's settings are one block: name, Reset and Shown switch on top, then Place and size, Inside the space and Margin.
- Card parts are spaces, like a div in a web page. X and Y move the space and Width and Height size it (100 % is the whole widget). Moving never changes a size, and a space stops at the widget's edge.
- Every part has **Align** (a 3 x 3 grid) and **Scale**. The cover, buttons, seek bar, corner buttons and sync row keep their own size inside the space; Scale makes them bigger or smaller, never past the space. The text, clock and card panel fill the space; Scale is how much of it they take. The lyrics and visualizer have one Align, the same as on their own pages.
- Margin only: Padding is gone, since it did the same thing. Margin moves the cover and buttons and shrinks the parts that fill their space.
- A **Color: From the cover** switch for the cover frame, card panel, clock, corner buttons and sync row. The card panel and the lyrics' shadow, outline and highlight also have **Color from**: the cover or my own color.
- The corner buttons and the sync row moved into the Buttons group, and follow the Hidden switch (in wide layouts they showed although it said Hidden).
- Title and artist follow Align, shrink to fit a small space, keep the frosted plate whole, and the details drawer stays inside the widget.
- Settings of a kind look and work the same: every alignment is the Align grid, every number a typeable box, every on/off setting a switch.
- Buttons shrink to fit their box and each clickable area is exactly the round button, so previous no longer misses with shuffle and repeat on.
- Fixed a title being cut to just the artist ("Radiohead - Let Down + Choir (Complete) NEW VERSION" was searched as "Radiohead").
- Fixed the visualizer-style test name that stopped `-DBUILD_TESTS=ON` from configuring. GitHub actions are kept current by Dependabot.

## 3.1.0

- Romanization now covers more languages: Russian, Greek, Arabic, Hebrew, Thai, Hindi and other scripts, besides Japanese, Korean and Chinese.
- The lyrics library has a **Language** section: pick the song's lyric language and the language its romanization is made for (or turn romanization off for that song).
- On the Card page, a part's X, Y, Width and Height are now a percentage of the widget's own size (not pixels), and a moved or resized part keeps that share when the widget is resized.
- The Lyrics and Visualizer position settings show a small "managed in the Card page" notice, and hide the settings that do not apply, while the card places those parts.
- The background and glow settings moved to the General page and apply with or without the card; the Card page has a separate, optional **Card panel** (show, place, size, opacity) that no longer hides or moves the widget's background.
- Background None now draws nothing at all: the light edge, bottom shade and film grain no longer leave a box around the widget.
- Card page: every part has **Margin** and **Padding** (top, right, bottom, left, in % of the widget) next to its X, Y, Width and Height, and the position guide explains them.
- Card parts can no longer reach past the widget: X + Width and Y + Height stop at 100 %, and an older, larger edit is cut to the widget.
- Card page: a part's X, Y, Width and Height are now stored as exact shares of the widget, so 0 / 0 / 100 % / 100 % is the whole widget at any size (before, it was measured against the layout's default size and could land elsewhere on a wider or flatter widget).
- Corner radius is its own setting for the widget's background (General) and for the card panel (Card), both Square by default.
- Card page: Width and Height count from X and Y to the widget's edge, so 100 % always reaches the right or bottom edge. Number boxes are plain text fields with - and + buttons: typing no longer gets rewritten.
- A fixed-size widget fills the whole area Plasma gives it, so its background and visualizer reach the real edges.
- Card page: the corner buttons and the sync row now fill their box like every other part: Width, Height and Opacity can be set, and the buttons and the sync text grow or shrink to fit.
- Visualizer: the cover's colors are pushed toward a saturated mid tone on the bars and waves (they were the soft, light tones made for text). New setting Visualizer, Colors, **Cover color strength** (80 % by default, 0 = as before).
- Sparkles and Gravity sparks now spawn their sparks on every beat. They used to need a paint on the very frame the beat started, so most beats were missed whenever the canvas painted less often than the music updated. A new test (`tests/viz.test.js`) runs every canvas style on silence, loud music and odd sizes, and checks the beats.
- Sparkles and Gravity sparks: the bars under the sparks are drawn much stronger (85 % instead of 35 % opacity), so their color shows.
- `lyric-widget.sh` sets up a new system by itself: it installs the build tools (pacman, apt, dnf or zypper), uses the ready-built package on Arch (checked against `SHA256SUMS`) or builds from source, sets up the romanization, restarts Plasma and runs the system check. New `--source` option; uninstall removes a package install with pacman.
- Releases now carry a ready-built Arch Linux package (`lyric-widget-<version>-1-x86_64.pkg.tar.zst`, install with `sudo pacman -U`): everything the widget needs, nothing to compile. CI builds it in a clean Arch container (`packaging/release/PKGBUILD`, `build-arch.sh`). The package also installs `setup-romaji.sh` for accurate Japanese romanization.
- Corner buttons: the buttons keep a sensible size (20 to 40 px), X can be set to 100 %, and a new **Buttons** setting picks Automatic, Side by side or Stacked.
- Lyrics library: no scrolling. The options are a Song section that is always shown, then folded sections (Language, Timing; one open at a time) in the settings pages' style, with Get lyrics and Save always in view, and they go under the lyrics in a narrow window. Time boxes take any value in seconds, or minutes and seconds (`1:30`), with no 60 s limit.
- Shorter text across the settings pages.

## 3.0.1

A small fix.

- The play / pause button no longer sits higher than Previous and Next: the smaller buttons are centered on it.

## 3.0.0

A big update to how looks work, a faster and clearer settings window, and fixes for the lyrics library and for skipping songs in Chrome.

- **A look no longer takes over everything.** It turns the visualizer on (and the card, for a card look) and sets the visualizer and card settings it is about. It leaves your lyrics, reduced motion, battery saver and dark-text choice alone, and the 16 visualizer looks no longer turn the card or the lyrics off. A look now also resets the visualizer's position and colors, the card's color sources and the layout edits, so it is a full snapshot (and so is **Save current look**).
- **Go back:** picking a look saves the setup it replaces as "Before the last look". A **Go back** button on the Looks page (and an entry in the widget's right-click menu, next to **Random look**) returns to it.
- Saving, favoriting and deleting looks no longer waits for Apply.
- **Lyrics library edits the song the widget is showing.** The library window used a player finder of its own, so with more than one player or tab (or with your player settings) it could pick another song than the widget did, save the lyrics under that song, and the widget never loaded them. It now follows the widget's own song, key and playing position (the settings dialog's copy uses the widget's "any player" and website settings).
- **Opening a settings page no longer freezes the window.** The first visit to a page took up to 1.8 s (Card), 0.9 s (Visualizer) and 0.6 s (Lyrics, Audio input) with the window stuck; it is now built a piece at a time (the longest stall measured is under 0.3 s, with "Opening the page…" in the footer), and the live preview redraws once when a page has filled itself instead of once per setting. Going back to a page was already instant.
- **Next and Previous greyed out** in Plasma's Media Player (and the media keys doing nothing) with YouTube Music in Chrome: the browser extension (now 0.3.0: reload it in `chrome://extensions` and reload the tab) registers the page's Next and Previous actions again every few seconds, which is what Chrome needs to report that it can skip. When Chrome still does not answer, the widget says so over the lyrics instead of doing nothing.
- **The hover button "Look for other lyrics"** (the reload icon): it no longer shows the same lyrics again under another id (copies identical to what is on screen are skipped), and every answer is shown over the widget for a few seconds ("Looking for other lyrics…", "Other lyrics from lrclib (kept for this song)", "No other lyrics found. Press again to start over.", "You saved these lyrics yourself. Remove them in the library to look for others."). Before, the answers were hidden behind the lyrics, so the button seemed to do nothing for a song you had saved.
- **Remove** in the library also forgets the cached result, so the widget really looks the song up again instead of showing the same wrong lyrics from the cache.
- Music videos named "Song - Artist" with a credit on the right ("平行線 - Eve × suis from ヨルシカ MV") are searched as that artist's song first, and a video named in two scripts ("平行線 - Heikousen") is searched with the player's artist under each name. A romaji title now also matches the database's original-script title when the artist and the length agree (YouTube Music shows "Heikousen", the databases have "平行線"). Piano and music-box versions are skipped.
- Music videos: titles that end in "Music Video", "Official MV", "Official Music Video 4K", "-Music Clip-", "- Topic" or repeat the artist ("... / Ado") are cleaned before lyrics are searched, and "Song | Other name" is tried under each name.
- **A tidier repository.** The scripts are in `scripts/` (`build.sh`, `uninstall.sh`, `setup-romaji.sh`, `doctor.sh`), so the top folder holds only the project files; the README, the website and the contributor notes describe the new layout. Run `./scripts/build.sh` from a clone (the release installer, `lyric-widget.sh`, is unchanged and still works for older releases).
- "Visualizer: off" now means off: Hero wave, Orbit and Poster no longer draw it on their own. A note on the Card page says those layouts need it.
- "Look up the song online" only works while the song details are on (it kept sending song names after its switch was hidden).
- "Blur the desktop behind" only applies to the glass backgrounds it is shown for.
- Removed settings that did nothing: Glass tint and the "Size in a panel" group (Fill the panel's length, Fixed length, Minimum length, Fill the panel's thickness).
- Audio input: Channels is one or two, and Auto connect is Never, Only at the start or Keep reconnecting (the old ranges were wrong for cava).
- The Reset button of the Card, Layout group no longer clears the edits of every layout. Cover and title size are set in one place each.
- The settings previews use all your settings (the card preview ignored your lyric font and colors, and the Looks preview showed only the visualizer). The Looks preview shows what the widget shows now.
- **Settings window:** the preview sits centered on its own stage, the first group of a page is open, **Open all** and **Close all**, a clearer notice when a part is off, Apply waits for changes and the footer counts them ("3 changes not applied yet", Close becomes Discard and close), Looks has filters and no list inside the page, and the Looks page has a brush icon.
- "Nothing is playing yet: start a song in Spotify or your browser." instead of "Waiting for Spotify or Chrome…".

## 2.4.0

- The **Layout** page is gone. On the Card page every part has its on/off switch, place and size next to its other settings (Background, Cover, Buttons, Seek bar, Title and details, Lyrics and visualizer, Corner buttons). The changes belong to the layout in use, and **Reset this layout** puts them back.
- The cover can be turned on and placed in any layout, including the ones that have none (Hero wave, Poster, Compact).
- A color for the song title (the buttons and the seek bar already had one).
- Next and Previous on YouTube Music: when Chrome's media controls stop answering, the browser extension (version 0.2.0, reload it after updating) presses the page's own button, so Chrome no longer needs a restart.

## 2.3.0

- The looks have their own **Looks** page, between Card and Sources. The Visualizer page now starts at Style.
- "Edit the layout" moved from the Card page to its own **Layout** page, after Looks. The Looks and Layout pages have no folding heading.
- Fixed the pictures of the Slim strip, Mirrored minimal and Compact looks, and tall pictures that ran out of the landing page viewer.
- Fixed settings that a look could no longer change once you had edited them by hand: a look now updates every control, and you can edit it afterwards.
- Removed the KDE Store packaging: the Store package, the plugin-only installer, the setup screen shown when the plugin is missing, and the `--plugin-only` and `--source` options of `lyric-widget.sh`. The widget is distributed from GitHub (the release installer, `build.sh`, or the Arch package).

## 2.2.0

- The KDE Store package carries the plugin's source and the installer. When the plugin is missing, the widget shows a setup screen with an **Install the plugin** button instead of an error: it builds the plugin from the package, asks for your password once and restarts Plasma.
- The release installer `lyric-widget.sh` has `--plugin-only` (for a widget installed from the Store) and `--source DIR` (build from a folder you already have).
- `install.sh` in the repository installs the plugin and its data without the widget files.
- New community files: issue forms, a pull request template, `CONTRIBUTING.md`, `SECURITY.md` and `CODE_OF_CONDUCT.md`.
- The website's Install section has tabs for the release script, building from source and the Arch package.

## 2.1.0

- 36 built-in looks as picture cards, with Random look, Look of the day and Save current look.
- Live previews with a "Listen to my music" pill on the Lyrics, Visualizer and Card pages.
- Visualizer colors from the album cover, a next-songs check and a browser-extension connection test.
- A layout editor with X, Y, Width and Height in pixels on a snap grid.
- The "Turn it on" notices and looks now also change the General page, so Apply no longer turns them off again.
- A one-file installer, updater and uninstaller attached to each release, and a KDE Store package.
