import 'package:flutter/material.dart';

import '../data/elementary_english_content.dart';
import '../domain/learning_item.dart';

const _symbols = [
  '👋 👋 🙏 🙌 ✅ ❌ 🏷️ 🧑‍🤝‍🧑 👩‍🏫 🎒',
  '👩 👨 👧 👦 👶 👨‍👩‍👧‍👦 👵 👴 👦 👧',
  '🏫 📚 🖊️ ✏️ 🗄️ 🪑 🎒 👩‍🏫 📖 ❓',
  '🔴 🔵 🟢 🟡 ⚫ ⚪ 🌸 🟠 🟣 🟤',
  '1️⃣ 2️⃣ 3️⃣ 4️⃣ 5️⃣ 6️⃣ 7️⃣ 8️⃣ 9️⃣ 🔟',
  '🐈 🐕 🐦 🐟 🐇 🐎 🐄 🐖 🦆 🐻',
  '🍎 🍌 🍞 🍚 🥚 🥛 💧 🧃 🍰 🧀',
  '🧑 👁️ 👂 👃 👄 ✋ 🦶 🦵 💪 💇',
  '🏠 🛋️ 🚪 🪟 🪑 🛏️ 🍳 🚽 🪴 💡',
  '☀️ 🌙 ⭐ 🌤️ ☁️ 🌧️ ❄️ 🌳 🌼 🏞️',
  '🏃 🚶 🤸 🪑 🧍 📖 ✍️ 🎤 💃 🎮',
  '🌅 🌇 🌆 🌙 📅 ⏭️ ⏮️ 🗓️ 📆 🎉',
];

final _pictureSymbols = _symbols
    .expand((row) => row.split(' '))
    .toList(growable: false);

String? elementaryPictureSymbol(LearningItem item) {
  final index = elementaryEnglishContent.indexWhere(
    (candidate) => candidate.id == item.id,
  );
  if (index < 0 || index >= _pictureSymbols.length) return null;
  return _pictureSymbols[index];
}

class ElementaryPictureCue extends StatelessWidget {
  const ElementaryPictureCue({required this.item, super.key});

  final LearningItem item;

  @override
  Widget build(BuildContext context) {
    final symbol = elementaryPictureSymbol(item);
    if (symbol == null) return const SizedBox.shrink();
    return Semantics(
      label: '${item.primaryTranslation} 그림 단서',
      image: true,
      child: ExcludeSemantics(
        child: Text(
          symbol,
          key: const Key('elementary-picture-cue'),
          style: const TextStyle(fontSize: 64),
        ),
      ),
    );
  }
}
