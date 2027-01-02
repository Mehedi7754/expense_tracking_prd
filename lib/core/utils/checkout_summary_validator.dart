/// Validates mandatory attendance checkout work summaries per `01-home-hr/slide-25`
/// and `client_requirements_map` (1–2 meaningful sentences, max 500 characters,
/// supporting Bangla danda `।` / `\u0964`).
class CheckoutSummaryValidator {
  CheckoutSummaryValidator._();

  static const int minChars = 10;
  static const int maxChars = 500;
  static const int minSentences = 1;
  static const int maxSentences = 2;

  static int countSentences(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return 0;
    final parts = trimmed
        .split(RegExp(r'[.!?\u0964]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.length;
  }

  /// Returns `null` when valid, or a clear user-facing error message when invalid.
  static String? validate(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) {
      return 'Work/task summary is required before checking out.';
    }
    if (text.length < minChars) {
      return 'Please write a meaningful summary (at least $minChars characters).';
    }
    if (text.length > maxChars) {
      return 'Summary must not exceed $maxChars characters (currently ${text.length}).';
    }
    final sentences = countSentences(text);
    if (sentences < minSentences) {
      return 'Please provide 1–2 meaningful sentences describing today\'s work.';
    }
    if (sentences > maxSentences) {
      return 'Please keep the checkout summary concise (maximum 2 sentences).';
    }
    return null;
  }
}
