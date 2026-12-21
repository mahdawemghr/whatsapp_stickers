import 'package:flutter/material.dart';

import 'theme.dart';

/// Emoji WhatsApp uses to suggest a sticker; offered as quick picks.
const emojiChoices = [
  '😀',
  '😂',
  '😍',
  '😎',
  '🥰',
  '😢',
  '😡',
  '😴',
  '👍',
  '🙏',
  '👋',
  '❤️',
  '🔥',
  '🎉',
  '🤔',
  '😮',
];

/// Up to three, never none (WhatsApp needs at least one). Picking a fourth
/// lets go of the oldest pick.
List<String> toggleEmoji(List<String> picked, String emoji) {
  if (picked.contains(emoji)) {
    return picked.length > 1 ? ([...picked]..remove(emoji)) : picked;
  }
  return [...(picked.length == 3 ? picked.skip(1) : picked), emoji];
}

class EmojiPicker extends StatelessWidget {
  const EmojiPicker({
    super.key,
    required this.picked,
    required this.onChanged,
    required this.highlight,
  });

  final List<String> picked;
  final ValueChanged<List<String>> onChanged;
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // Keep any emoji a sticker already had, even if it isn't a quick pick.
    final choices = [
      ...emojiChoices,
      for (final e in picked)
        if (!emojiChoices.contains(e)) e,
    ];
    return Wrap(
      children: [
        for (final emoji in choices)
          Semantics(
            button: true,
            selected: picked.contains(emoji),
            child: InkResponse(
              onTap: () => onChanged(toggleEmoji(picked, emoji)),
              radius: 24,
              child: AnimatedContainer(
                duration: Motion.press,
                width: minTapTarget,
                height: minTapTarget,
                margin: const EdgeInsets.all(2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: picked.contains(emoji)
                      ? highlight
                      : Colors.transparent,
                  border: Border.all(
                    color: picked.contains(emoji) ? palette.ink : palette.line,
                    width: picked.contains(emoji) ? 2 : 1,
                  ),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 22)),
              ),
            ),
          ),
      ],
    );
  }
}
