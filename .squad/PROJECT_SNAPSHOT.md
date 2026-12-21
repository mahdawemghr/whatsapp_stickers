# Project snapshot — whatsapp_stickers
- Flutter 3.47.6 / Dart ^3.13. Fresh template (lib/main.dart counter app). One commit.
- Targets: Android + iOS (v1). iOS can't be built on this Linux machine.
- App id: com.example.whatsapp_stickers (to change).
- Storage: on device only, no backend, no accounts.
- Architecture (planned): MVVM with ChangeNotifier, repository over local files
  (official Flutter architecture guidance). Plain Navigator, few screens.
- Native code: Kotlin ContentProvider + intent for WhatsApp; Swift pasteboard for iOS;
  ML Kit subject segmentation (Android) / Vision (iOS 17+) for cut-out.
- Media: FFmpeg (ffmpeg_kit_flutter_new_video, LGPL) encodes all WebP output.
- Tests: flutter_test; analyzer flutter_lints.
- Skill map: Maryam -> frontend-design, design:*; Yousif -> flutter-apply-architecture-best-practices
  (if installed); Muntadhar -> flutter-add-widget-test (if installed); bugs -> systematic-debugging.
