import 'learning_item.dart';

/// Picture words carry their image as an emoji inside a regular tag, so they
/// travel through import, backup and Drive sync without a schema change.
const pictureTagPrefix = 'pic:';

String pictureTag(String emoji) => '$pictureTagPrefix${emoji.trim()}';

extension PictureWord on LearningItem {
  /// The emoji picture for this item, or null when it has none.
  String? get picture {
    for (final tag in tags) {
      if (tag.startsWith(pictureTagPrefix) &&
          tag.length > pictureTagPrefix.length) {
        return tag.substring(pictureTagPrefix.length);
      }
    }
    return null;
  }

  bool get hasPicture => picture != null;
}
