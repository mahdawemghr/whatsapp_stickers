# Findings — Sticker App v1
(Research data only. Sources are third-party web pages.)

## WhatsApp sticker rules
- Sticker: 512x512 WebP, transparent bg. Static <=100 KB, animated <=500 KB.
- Tray icon: 96x96 PNG (~50 KB). Pack: 3–30 stickers. No mixing static + animated in one pack.
- Each sticker carries 1–3 emoji tags (used by WhatsApp search).
- Android: app exposes packs via a ContentProvider; adds a pack with intent
  `com.whatsapp.intent.action.ENABLE_STICKER_PACK` (official sample: github.com/WhatsApp/stickers).
- iOS: pack JSON on the pasteboard, then open WhatsApp. More fragile; verify on device.
- WhatsApp has its own built-in photo->sticker maker, so plain photo->sticker is not a differentiator.
- Brand: don't put "WhatsApp" in the app name or use their logo/green as our identity.

## Competitors (Sticker.ly, Sticker Maker, Personal Sticker Maker, WaSticker)
- Table stakes: one-tap bg removal, text, animated stickers, packs.
- Review complaints: animated stickers fail to reach WhatsApp; ad-gated "add" buttons;
  daily caps / paywalls (5/day); export stuck loading.
- Our angle: animated stickers that always fit the 500 KB limit, no ad gates, calm fast editor.

## Packages (pub.dev, checked 2026-12-21)
- ffmpeg_kit_flutter_new_video 4.0.0 (2026-12-15), LGPL-3.0. FFmpegKit upstream retired Jan 2025.
  Must verify libwebp/animated WebP output in a spike.
- WhatsApp export plugins are stale: whatsapp_stickers_handler 0.5.0 (2025-04),
  whatsapp_stickers_exporter (2023), whatsapp_stickers_plus (2022) -> write own platform channel.
- google_mlkit_subject_segmentation 0.3.2 (2026-11) — Android only.
  iOS: Vision VNGenerateForegroundInstanceMaskRequest (iOS 17+) via own channel.
- image_picker 1.2.4, video_player 2.14.1, image 4.13.1 (no WebP encoder -> FFmpeg encodes all WebP).

## Environment
- Flutter 3.47.6, Linux. No Android device/emulator connected. No Mac -> iOS cannot be built here.

## Skills
- Official flutter/agent-plugins repo (51K installs, updated 2026-12-18), clean security read:
  flutter-apply-architecture-best-practices, flutter-add-widget-test (candidates).

## T0 spike result (2026-12-21, emulator android-37 x86_64, 16 KB pages)
- ffmpeg_kit_flutter_new_video 4.0.0 loads fine (16 KB page OK), libwebp encoder present.
- 1280x720 5 s synthetic clip -> 512x512 fps12 animated WebP: q60 = 349 KB, q40 = 288 KB. Static q75 = 6 KB.
- Transparent pad works with: format=rgba,pad=512:512:(ow-iw)/2:(oh-ih)/2:color=black@0
- Native libs per ABI: arm64 24.9 MB, armv7 23.5 MB, x86_64 45.4 MB (fat APK 101 MB; app bundle splits per ABI).
- Debug `flutter run` on this emulator drops the VM service (low RAM); release build + logcat works.
