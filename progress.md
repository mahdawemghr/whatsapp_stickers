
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

## 2026-12-22 — Sticker sound + too-big dialog
- WhatsApp added third-party sticker sounds on 2026-12-11 (WhatsApp/stickers Android README "Sticker sounds", wiki "Sticker-Sounds", issue 1163): optional `sticker_sound_file_name` column; Opus in Ogg (.opus) or AAC in MP4 (.m4a, no edit list); ≤10 s, ≤256 KB; WhatsApp Android 2.26.48.10+ / iOS 2.26.48.23+; one bad sound rejects the whole pack; older WhatsApp ignores sounds. Reported issues: rollout was server-side gated; WhatsApp Business rejected sound packs in one report.
- Encoder: encodeSound — mono 32k Opus via FFmpeg's built-in encoder (`-c:a opus -strict -2`; this ffmpeg-kit build has no libopus), atempo chain to match the sticker speed, loudnorm + aresample=48000:async=1:first_pts=0, cut to sticker length; AAC .m4a (-use_editlist 0) fallback; silent videos give no sound.
- Sticker.sound in packs.json; file `<id>_sound.opus` in the pack folder; provider adds the column, serves the file (audio/ogg, audio/mp4) only if listed.
- Editor: "Sound in the sticker" switch (trim tab), linked to the preview speaker; kept in the recipe. Grid shows a speaker badge; sticker view has a play-sound button (video_player).
- Too-big: makeStickerFlow → dialog (Cancel / Edit again / Make smaller); smaller = lower quality + fps ladders; second failure hides Make smaller and suggests a shorter/calmer part.
- iOS: PeelyNative.swift does NOT send sounds yet (needs the iOS README format + a Mac).
- Verified: analyze clean, 42 tests pass, APKs built (arm64 48.3 MB). FFmpeg sound command NOT run anywhere (no desktop ffmpeg); not verified on a phone or in WhatsApp.
