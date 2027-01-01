int? parseTaskDuration(String input) {
  final value = input.trim().toLowerCase();
  final plain = int.tryParse(value);
  if (plain != null) return plain > 0 ? plain : null;
  final match = RegExp(r'^(?:(\d+)h\s*)?(?:(\d+)m)?$').firstMatch(value);
  if (match == null) return null;
  final minutes =
      (int.tryParse(match.group(1) ?? '') ?? 0) * 60 +
      (int.tryParse(match.group(2) ?? '') ?? 0);
  return minutes > 0 ? minutes : null;
}
