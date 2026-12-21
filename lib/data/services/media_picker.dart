import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Why a pick failed, so the screen can say something useful.
enum PickProblem { noApp, wrongKind, unreadable, camera }

class PickException implements Exception {
  const PickException(this.problem);

  final PickProblem problem;

  @override
  String toString() => 'PickException($problem)';
}

/// Gets a photo or video from the phone.
///
/// On Android, choosing opens the phone's own app chooser (its gallery, its
/// file manager, Google Photos and so on), and the file is copied into the
/// app's cache. iOS has no chooser, so it opens the photo library.
class MediaPicker {
  MediaPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  static const _channel = MethodChannel('peely/media');
  final ImagePicker _picker;

  /// The picked file's path, or null when the user backed out.
  /// [title] heads the Android app chooser.
  Future<String?> choose({required bool video, required String title}) async {
    if (!Platform.isAndroid) {
      final file = video
          ? await _picker.pickVideo(source: ImageSource.gallery)
          : await _picker.pickImage(source: ImageSource.gallery);
      return file?.path;
    }
    final Map<Object?, Object?>? picked;
    try {
      picked = await _channel.invokeMapMethod<Object?, Object?>('pick', {
        'video': video,
        'title': title,
      });
    } on PlatformException catch (e) {
      throw PickException(
        e.code == 'no_app' ? PickProblem.noApp : PickProblem.unreadable,
      );
    }
    if (picked == null) return null;
    final path = picked['path'] as String;
    final type = picked['type'] as String?;
    // File managers don't always respect the type filter.
    if (type != null && !type.startsWith(video ? 'video/' : 'image/')) {
      await File(path).delete().catchError((_) => File(path));
      throw const PickException(PickProblem.wrongKind);
    }
    return path;
  }

  /// A new photo or clip from the camera, or null when the user backed out.
  Future<String?> capture({required bool video}) async {
    try {
      final file = video
          ? await _picker.pickVideo(source: ImageSource.camera)
          : await _picker.pickImage(source: ImageSource.camera);
      return file?.path;
    } on PlatformException {
      throw const PickException(PickProblem.camera);
    }
  }
}
