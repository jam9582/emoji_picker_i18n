## 1.1.1

* **Emoji no longer follow the system font scale.** An emoji is closer to an icon than to text, but it is drawn as a glyph, so raising the OS font size (Android Display → Font size, iOS Text Size) grew the emoji while the grid cell — sized from `EmojiGridConfig.cellExtent` — stayed put. At larger scales emoji overflowed their cells, touched each other, and clipped. The grid and the skin-tone popup now render at the size you configure, whatever the system setting. Surrounding text (search field, labels, empty states) still scales normally.

## 1.1.0

Tofu (□) filtering now works out of the box, with no async and no flicker.

* **On by default.** The picker detects what the device can actually render and hides the rest — no configuration needed.
* **Synchronous detection.** It measures glyph widths (unrenderable emoji come out a telltale width) instead of rendering pixels, so filtering is done before the first frame. No □ ever flashes, no waiting, no loading state. This is per-glyph accurate — it even catches emoji the standard marks as old but the device still can't draw (e.g. 👁️‍🗨️).
* **`EmojiPickerI18n(versionFilter:)`** — choose the strategy: `EmojiVersionFilter.auto()` (default), `.none()` (show everything), or `.fixed(version)` (filter by a version you already know).
* **`EmojiPickerI18n(onDetectionResult:)`** — optional callback reporting whether the device was filtered or width was inconclusive. The library never puts messaging on screen itself.
* **`EmojiPickerI18n.warmUpDetection(search)`** — run detection at app startup so the first picker open skips it. The result is cached per session (never persisted — an OS update can change what the device supports).
* **`EmojiSearch.withFilter()`** — apply an arbitrary per-emoji filter without re-parsing the data, leaving the original engine untouched.
* `EmojiSearch` stays free of any Flutter dependency; both the width and pixel detectors live in their own files, guarded by a test.
* Unsupported flags are a known limitation of width detection — they fall back to their two-letter form rather than a □.
* Long-pressing an emoji that has skin-tone variants now gives a subtle haptic tick as the picker opens, matching mobile keyboards.

## 1.0.1

Documentation and metadata only — no code changes.

* Lead with multilingual search; Korean initial-consonant and Japanese kana search are now presented as additional features.
* Language-neutral (English) examples throughout, with Korean and Japanese examples kept to their dedicated sections.
* List supported languages by full name, not just code.
* Add `topics` and align the package description.

## 1.0.0

First public release.

### Search

* **28 languages built in**, all searchable at once — one picker finds both `고양이` and `cat`. Powered by Unicode CLDR data via [Emojibase](https://emojibase.dev).
* **Keyboard-grade Korean search** — initial consonants (`ㄱㅇㅇ`), mixed syllable + consonant (`고ㅇ`), and half-typed input (`고양ㅇ`), plus whitespace-insensitive matching.
* **Japanese kana normalization** — `ねこ`, `ネコ`, and `猫` all match, with no dictionary (Unicode arithmetic).
* Six-tier ranking (exact > prefix > contains, name before tags) so the best match comes first.
* The search engine (`EmojiSearch`) is usable on its own, independent of the widget.

### Rendering & device support

* **Old-device tofu (□) filtering** — `detectMaxEmojiVersion()` measures which emoji the device can actually render (pure Dart, works on iOS, desktop, and web too) and `EmojiSearch(maxEmojiVersion:)` hides the rest. Only late-added skin-tone variants are dropped; base emoji always stay. Detection failure falls back to showing everything.
* Emoji normalization (`normalizeEmoji`, `sameEmoji`) so presentation-selector differences (U+FE0F) don't break recents deduplication.

### Widget

* `EmojiPickerI18n` widget with always-on live search, category tabs, skin-tone long-press picker, and recently used.
* Fully configurable via `EmojiPickerTheme` and the per-part configs (`EmojiSearchBarConfig`, `EmojiCategoryBarConfig`, `EmojiGridConfig`, `EmojiSkinToneConfig`, `EmojiRecentsConfig`) — search bar and category bar can sit at the top or bottom.
* Colors fall back to the app's `ColorScheme` (light/dark for free) when no theme is given.
* Pluggable recents storage via `RecentEmojiStorage`; defaults to `shared_preferences`.
