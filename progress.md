
## 2026-12-22 — Editor tabs, app chooser, re-editing, publish prep
- Editor rebuilt around tool tabs (Trim / Crop / Text / Background / Emoji); gestures only move what the open tab is about. Crop: rotate 90°, flip, fit, fill, zoom slider, grid. Text: dashed frame, size + turn sliders with snap to level.
- Video: rotate/flip/crop (FFmpeg hflip + transpose, matches preview), live frame while dragging trim handles, tap video to play/pause, sound toggle on the preview corner, clearer "stickers are silent" note.
- Make sticker moved to the top bar; leaving with changes asks first.
- Photo/Video now open Android's own app chooser (ACTION_GET_CONTENT + createChooser, native in MainActivity, channel stikr/media) with a format filter; camera is a separate button. file_picker removed.
- Every new sticker keeps a recipe (settings + source: 512 px photo PNG / 720p MPEG-4 copy of the picked part) next to it in the pack folder, so photo AND video stickers can be edited later. Old video stickers explain they can't.
- Publish prep: new app icon (adaptive + themed + legacy + iOS + store 512), launch colour light/dark, release signing from android/key.properties (gitignored), store/PRIVACY.md and store/LISTING.md drafts.
- Verified: analyze clean, 37 tests pass, APKs built (arm64 48.2 MB). Not verified on a phone.

## 2026-12-22 — Renamed to Peely
- User chose the name Peely (matches the peeled-corner icon). App ID com.mahdi.peely (Android applicationId/namespace, Kotlin package folder, iOS bundle id), launcher label, Arabic title بيلي, channels peely/*, PeelyApp, PeelyNative.swift, store docs.
- The new ID installs as a separate app: packs in the old Stikr test copy don't carry over.
- Verified: analyze clean, 37 tests pass, APKs built; merged manifest shows package com.mahdi.peely and provider com.mahdi.peely.stickercontentprovider. Not verified on a phone.
