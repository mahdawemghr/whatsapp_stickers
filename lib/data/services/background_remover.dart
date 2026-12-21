import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_subject_segmentation/google_mlkit_subject_segmentation.dart';

enum CutoutProblem { notReady, noSubject, unsupported }

class CutoutException implements Exception {
  const CutoutException(this.problem);
  final CutoutProblem problem;
}

/// Cuts the main subject out of a photo with ML Kit, on the phone.
/// Android: ML Kit, model via Google Play services. iOS: Apple Vision.
class BackgroundRemover {
  BackgroundRemover({required this.workDir});

  final Directory workDir;
  SubjectSegmenter? _segmenter;

  /// [png] in, the subject on a clear background out (same size, PNG).
  Future<Uint8List> cutOut(Uint8List png) async {
    if (Platform.isIOS) return _cutOutIos(png);
    if (!Platform.isAndroid) {
      throw const CutoutException(CutoutProblem.unsupported);
    }
    await workDir.create(recursive: true);
    final input = File(
      '${workDir.path}/${DateTime.now().microsecondsSinceEpoch}_cut.png',
    );
    await input.writeAsBytes(png);
    try {
      _segmenter ??= SubjectSegmenter(
        options: SubjectSegmenterOptions(
          enableForegroundBitmap: true,
          enableForegroundConfidenceMask: false,
          enableMultipleSubjects: SubjectResultOptions(
            enableConfidenceMask: false,
            enableSubjectBitmap: false,
          ),
        ),
      );
      final result = await _segmenter!.processImage(
        InputImage.fromFilePath(input.path),
      );
      final bitmap = result.foregroundBitmap;
      if (bitmap == null || bitmap.isEmpty) {
        throw const CutoutException(CutoutProblem.noSubject);
      }
      return bitmap;
    } on PlatformException catch (e) {
      // The first use can arrive before Play services finished downloading
      // the model; ML Kit reports that as an error with "download" in it.
      debugPrint('Cut-out failed: ${e.code} ${e.message}');
      final waiting = '${e.message}'.toLowerCase().contains('download');
      throw CutoutException(
        waiting ? CutoutProblem.notReady : CutoutProblem.noSubject,
      );
    } on MissingPluginException {
      throw const CutoutException(CutoutProblem.unsupported);
    } finally {
      if (await input.exists()) await input.delete();
    }
  }

  static const _ios = MethodChannel('peely/cutout');

  /// iOS uses Apple's Vision subject lift (iOS 17+), via AppDelegate.
  Future<Uint8List> _cutOutIos(Uint8List png) async {
    try {
      final out = await _ios.invokeMethod<Uint8List>('cutOut', png);
      if (out == null) throw const CutoutException(CutoutProblem.noSubject);
      return out;
    } on PlatformException catch (e) {
      throw CutoutException(
        e.code == 'unsupported'
            ? CutoutProblem.unsupported
            : CutoutProblem.noSubject,
      );
    }
  }

  Future<void> close() async => _segmenter?.close();
}
