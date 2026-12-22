import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/app_localizations.dart';

/// Marks a sticker that has sound, like WhatsApp's own speaker mark.
class SoundBadge extends StatelessWidget {
  const SoundBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: L10n.of(context).soundBadge,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          shape: BoxShape.circle,
        ),
        child: const Icon(LucideIcons.volume2, size: 12, color: Colors.white),
      ),
    );
  }
}

/// Plays a sticker's sound once, the way WhatsApp does when it is tapped.
class PlaySoundButton extends StatefulWidget {
  const PlaySoundButton({super.key, required this.file});

  final File file;

  @override
  State<PlaySoundButton> createState() => _PlaySoundButtonState();
}

class _PlaySoundButtonState extends State<PlaySoundButton> {
  VideoPlayerController? _player;
  bool _playing = false;

  Future<void> _play() async {
    var player = _player;
    if (player == null) {
      player = VideoPlayerController.file(widget.file);
      try {
        await player.initialize();
      } on Object catch (error) {
        debugPrint('Sticker sound would not play: $error');
        await player.dispose();
        return;
      }
      if (!mounted) return player.dispose();
      player.addListener(_onChange);
      _player = player;
    }
    await player.seekTo(Duration.zero);
    await player.play();
  }

  void _onChange() {
    final value = _player!.value;
    final playing = value.isPlaying && !value.isCompleted;
    if (playing != _playing && mounted) setState(() => _playing = playing);
  }

  @override
  void dispose() {
    _player?.removeListener(_onChange);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: L10n.of(context).playStickerSound,
      child: Material(
        color: Colors.black.withValues(alpha: _playing ? 0.75 : 0.55),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _play,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(
              _playing ? LucideIcons.audioLines : LucideIcons.volume2,
              color: Colors.white,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }
}
