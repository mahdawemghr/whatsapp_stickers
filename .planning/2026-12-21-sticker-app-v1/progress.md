# Progress Log

## Session: 2026-12-21

### Current Status
- **Phase:** 1 - Requirements & Discovery
- **Started:** 2026-12-21

### Actions Taken
-

### Test Results
| Test | Expected | Actual | Status |
|------|----------|--------|--------|

### Errors
| Error | Resolution |
|-------|------------|

## 2026-12-21 — Session 1
- Interview done: Android+iOS, editing = crop/trim/cut-out/text (+ more), on-device storage, clean & minimal, "clear and simple UI/UX".
- User approved v1 feature list.
- Research saved to findings.md. Wrote .squad/PROJECT_SNAPSHOT.md, .squad/DESIGN.md, added .squad/tmp/ to .gitignore.
- Task plan drafted (T0–T15). Council Lite running.
- No code changed yet. No Android device connected; no Mac for iOS.
- Approved. Installed 2 Flutter skills, packages, Manrope. T0 spike PASSED on emulator (see findings).
- T1–T3 done. Raiz review of T2: 1 High (concurrent saves) + Mediums fixed; accent darkened to #CC4410 for AA. 17 tests pass, analyzer clean.
- Stage A code complete (T4–T6). Reviews: design (Maryam/Bo Ali) + quality (Raiz/Ali) — all High + most Medium fixed.
- 20 tests pass, analyzer clean. Release APK runs on emulator (pack screen verified by screenshot).
- NOT verified: Add to WhatsApp (WhatsApp not installed on emulator), adding a sticker end to end on device (screencap went stale; user appears to be using the emulator).
- Open Low items: list rows rebuild whole scroll view; packs screen copy "New pack" vs DESIGN "New sticker" (kept "New pack"); WhatsApp + Business both installed -> uses consumer app.

## 2026-12-21 — Visual redesign "Sticker sheet" (user picked A of 3)
- User found v1 look too plain ("simple" = easy to use, not plain). Rewrote .squad/DESIGN.md.
- Added Bricolage Grotesque (OFL, bundled) for display; fonts set via variable 'wght' axis.
- New: theme (mist/ink chrome, 6 cover colours), DieCutSticker (alpha dilate white edge + shadow), DashedSlot, Slap (signature: new sticker lands with spring + haptic), Pressable, SheetBackdrop (Hero card -> full-colour pack page).
- Pack covers saved per pack (`cover` in packs.json), next colour in turn; old packs fall back to an id hash.
- Fixed: button text was falling back to system font (TextTheme styles lacked fontFamily).
- Contrast: Bubblegum uses dark ink (white = 2.9:1).
- analyze clean, 21 tests pass. Screens rendered off-device (scratchpad/look). Release APK installed on emulator, not opened (user is signing in to WhatsApp).
- NOT verified on device yet: Hero flight, slap animation, dilate edge under Impeller.

## 2026-12-21 — Arabic, editor, حجي كتكوت packs, polish
- Arabic: gen-l10n (lib/l10n/app_en.arb, app_ar.arb, l10n.yaml, class L10n), follows phone language, in-app switch saved in settings.json. Lalezar (Arabic display) + Readex Pro (Arabic text), picked per string by hasArabic(); no letter-spacing on Arabic. RTL-safe insets, arrow icon flips.
- Errors are typed (Failure/Problem, EncodeProblem, AddPackFailure) and worded per language in the UI (ui/core/failure_text.dart).
- "In WhatsApp" state: Kotlin `addedPacks` uses WhatsApp's whitelist-check provider (consumer + Business); WhatsAppStatus refreshed on launch, on return to home, on app resume. Badge on home sheets; pack page shows "Added to WhatsApp" pill with a pop-in check.
- Rename is now a bottom sheet in the pack colour (no counter, big display type, ink cursor/handles, solid Save). Three-dot menu replaced by a trash button (confirm kept).
- Animations: home sheets deal in once (staggered, easeOutBack, reduced-motion aware); added-state switch + check pop; existing slap/press/Hero.
- Editor (new, opens after picking): live square preview, pinch/drag/double-tap reset framing, caption (6 colours, top/bottom, Arabic ok), white border for photos; videos: filmstrip + range, live looped muted preview at final speed, picks > 6 s speed up (max 4x / 24 s). No sound option: WhatsApp stickers are silent (animated WebP has no audio).
- Starter packs: assets/starter (manifest + 15 still + 8 animated "حجي كتكوت" stickers, made off-device with rembg + Pillow in scratchpad). Installed once on first launch only if the user has no packs; deletion sticks.
- Videos of the bird were not usable for cut-outs (tiny/far, behind cage bars), so animated stickers are animated photo cut-outs.
- Verified: flutter analyze clean, 30 tests pass. Release APKs built (split per ABI): build/app/outputs/flutter-apk/app-arm64-v8a-release.apk (51.9 MB). NOT verified on a phone yet: editor gestures/video preview, FFmpeg filter graph for edited clips on device, WhatsApp added-state check, starter install on device.

## 2026-12-21 — Free caption, background removal, roadmap T11–T14
- Caption is free: drag anywhere, pinch to resize, twist to rotate (snaps level near 0°). Touch on caption moves caption, elsewhere moves photo. Works for video (caption baked into the overlay PNG).
- Background removal (photos, optional): google_mlkit_subject_segmentation (added with user's request), model fetched at install via manifest meta-data. Cut-outs get a shaped white die-cut edge (dilate). Touch-up brush: erase/restore, size, undo, checkerboard while brushing.
- Emoji tags (1–3) per sticker, passed to WhatsApp. Chat preview sheet (WhatsApp-like wallpaper + bubble).
- iOS: StikrNative.swift — WhatsApp pasteboard export + Vision cut-out (iOS 17+), registered in pbxproj. Not compiled (no Mac / swiftc here).
- Verified: analyze clean, 32 tests pass, release APKs built (arm64 52.1 MB). Not verified on phone: ML Kit cut-out, brush feel, caption gestures, edited video encode.

## 2026-12-21 — Sticker view
- Tapping a sticker opens a full view (Hero from the grid, fade route): swipe between stickers, "n of total", emoji shown, "Pack icon" badge on the first.
- Actions: Edit (still stickers: re-opens the editor on the sticker itself, border off by default; the result replaces it in place under a new id via PackRepository.replaceSticker), Emoji (shared EmojiPicker, saves on each tap), Make icon, Delete (confirm). Animated stickers have no Edit (original video isn't kept).
- Old long-press-style action sheet removed. EmojiPicker moved to ui/core/emoji_picker.dart.
- Verified: analyze clean, 34 tests pass, release APKs rebuilt. Not verified on a phone.

## 2026-12-21 — Cockatiel packs missing on user's phone
- Cause: starter packs were only installed when the user had no packs; the user updated over an earlier build that already had packs, so they were skipped (and the flag was set).
- Fix: install once regardless of existing packs (matched by name, no doubles), under a new settings key `starterPacksAdded` so phones that were skipped get them on this update. Home has a gift button "Get the حجي كتكوت packs" that re-adds any missing ones.
- Verified: analyze clean, 35 tests pass, APKs rebuilt. Not verified on a phone.

## 2026-12-21 — New حجي كتكوت character art (waiting on user)
- User disliked the photo cut-out packs; a code-drawn cartoon draft was also rejected.
- Decision: user makes character pictures in an AI image app; prompts in .squad/hajji_prompts.md (character + 12 moods + 12 outfits, no text, plain white background). "Sounds" meant moods, not audio — no audio package.
- Next: when pictures arrive, cut out (rembg), border, Iraqi captions, still + animated packs, replace assets/starter, rebuild.

## 2026-12-21 — New حجي كتكوت packs from the user's AI art
- 5 pictures (2 ChatGPT, 3 Gemini — two different styles). Cut out with edge flood-fill of white + rembg mask (keeps music notes), Iraqi captions, white die-cut, still (28–43 KB) and animated (24 frames @12fps, 234–499 KB) packs. Scripts in .squad/sticker_tools/ (cut.py, build.py, make_packs.py helpers).
- Starter packs are now versioned (manifest "version": 2, settings `starterPacksVersion`; old flag reads as 1). A newer set replaces the older packs of the same name on update.
- Old assets backed up in scratchpad old_starter_backup.
- Verified: analyze clean, 36 tests pass, APKs rebuilt (arm64 50.5 MB). Not verified on a phone.

## 2026-12-21 — Ready-made packs removed
- User asked to remove all bundled packs (after declining meme/film clips: copyright + stickers have no sound). Removed assets/starter, StarterPacks service + test, home gift button + strings, settings version key, pubspec asset entries.
- Backup of the removed files: scratchpad removed_starter/. Packs already on the user's phone stay until deleted with the trash button (no auto-delete of user data).
- Verified: analyze clean, 31 tests pass, APKs rebuilt (arm64 48.0 MB). Not verified on a phone.
