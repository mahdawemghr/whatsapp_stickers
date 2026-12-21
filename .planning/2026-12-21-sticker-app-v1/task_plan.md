# Task Plan: Sticker App v1

## Goal
A clean, simple Flutter app (Android + iOS) that turns a photo or video into WhatsApp
stickers, organises them in packs, and adds packs to WhatsApp, all on the device.

## Next Step
User installs the APK on their phone and tests: starter packs, editor, Arabic, Add to WhatsApp + added state. Then fix what they report.

## Current Phase
Phase 3 (build, Stage A)

## Phases

### Phase 1: Requirements & Discovery
- [x] Interview (platforms, editing tools, storage, look)
- [x] Competitor + spec + package research (findings.md)
- **Status:** complete

### Phase 2: Planning & Approval
- [x] Snapshot, DESIGN.md, task list
- [x] Council Lite — GO WITH CHANGES (skeleton first, iOS last, spike is a hard gate)
- [x] User approval (2026-12-21)
- **Status:** in_progress

### Phase 3: Build (Yousif, review pipeline) — reordered after Council
Stage A — walking skeleton (hard gate: one real sticker pack reaches WhatsApp on an Android phone)
- [x] T0 Spike (PASSED, see findings): FFmpeg video build -> static + animated WebP within limits, on device. If it fails: stop and rethink.
- [x] T1 Setup (name Stikr, id com.mahdi.stikr — placeholder): deps, app id/name, Manrope + theme tokens, Lucide icons (Phosphor dropped: broken on Flutter 3.47)
- [x] T2 Models + PackRepository (JSON index + files) + unit tests
- [x] T3 Export pipeline: WebP static/animated, auto-fit size loop, tray icon + tests
- [x] T4 WhatsApp Android (code done; NOT yet verified with real WhatsApp): ContentProvider + intent + error handling
- [x] T5 Packs (home) + Pack screen (grid, rename, reorder, delete, 3–30 rules)
- [x] T6 Pick source sheet + plain square-fit -> save (no editing yet)
Stage B — editor
- [x] T7 Editor shell + crop/position (photo + video)
- [x] T8 Video trim (max ~6 s) with preview; longer picks speed up to fit
- [x] T9 Text tool
- [x] T10 White border toggle
- [x] T11 Cut-out Android (ML Kit subject segmentation, optional toggle) + erase/restore brush with undo
- [x] T12 Chat preview + emoji tags (1–3). Size meter dropped: encoder auto-fits limits. Pack picker dropped: stickers are always made from inside a pack.
Stage C — iOS (written here, needs a Mac or cloud Mac build to verify)
- [x] T13 WhatsApp iOS: pasteboard + URL scheme (ios/Runner/StikrNative.swift) — WRITTEN, NOT COMPILED (no Mac)
- [x] T14 Cut-out iOS (Vision, iOS 17+) — WRITTEN, NOT COMPILED (no Mac)
- **Status:** pending

### Phase 4: Testing & Verification
- [ ] flutter analyze, flutter test
- [ ] Manual run on Android phone with WhatsApp installed
- **Status:** pending

### Phase 5: Delivery
- [ ] Report, suggested commit message, files list
- **Status:** pending

## Decisions Made
| Decision | Why |
|---|---|
| Own platform channel for WhatsApp export | All Flutter plugins stale (newest 2025-04) |
| FFmpeg encodes all WebP (static too) | Dart `image` has no WebP encoder; one pipeline |
| ffmpeg_kit_flutter_new_video (LGPL) | Maintained, avoids GPL obligations |
| MVVM + ChangeNotifier, plain Navigator | Few screens; no extra state/routing libs |
| Files + packs.json, no database | Packs are folders of files; ContentProvider serves them directly |
| No cut-out on video in v1 | Per-frame segmentation is slow and heavy; photo only |
| Ads: not in v1 code; proposed banner on packs list + optional reward ad after success | User asked 2026-12-21; awaiting decision (Council offered) |
| Sticker actions open on tap (not long-press) | Discoverable; DESIGN.md updated |

## Errors Encountered
| Error | Attempt | Resolution |
|-------|---------|------------|
| phosphor_flutter 2.1.0: IconData is final on Flutter 3.47 | 1 | Swapped to lucide_icons_flutter 4.0.5 |
| ContentWidth (Center) collapsed scroll view to 0 height | 1 | Side padding via LayoutBuilder |
| Emulator 2 GB RAM: app killed (signal 9), black screen | 1 | Relaunched emulator with -memory 4096 |
| Debug flutter run lost VM service on emulator | 1 | Use release build + logcat |
