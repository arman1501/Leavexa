class AppHelpers {
  AppHelpers._();

  static String initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';

    // Remove common prefixes (Dr., Prof., Engr., Mr., Ms., Mrs., Md.)
    final cleaned = trimmed
        .replaceAll(
          RegExp(
            r'^(?:(Dr\.|Prof\.|Engr\.|Mr\.|Ms\.|Mrs\.|Md\.)\s*)+',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    final target = cleaned.isNotEmpty ? cleaned : trimmed;
    final parts =
        target
            .replaceAll(RegExp(r'[^\p{L}\s]', unicode: true), '')
            .split(RegExp(r'\s+'))
            .where((p) => p.isNotEmpty)
            .toList();

    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final p = parts[0];
      return p.length >= 2 ? p.substring(0, 2).toUpperCase() : p.toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
