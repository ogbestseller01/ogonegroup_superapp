// lib/models/service_matcher.dart
//
// One place for "does this text mean this service?", shared by the Nearby
// search screen, the technician profile and the booking dialog.
//
// Tolerates case, spacing, punctuation, simple English plurals and word order:
// "AC Repair", "ac-repair", "A/C repairs" and "repair AC" all match.

import 'service.dart';

class ServiceMatcher {
  ServiceMatcher._();

  static final RegExp _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  static List<String> _tokens(String value) => value
      .toLowerCase()
      .replaceAll('&', ' and ')
      .split(_separators)
      .where((t) => t.isNotEmpty)
      .map(_singular)
      .toList();

  static String _singular(String t) =>
      (t.length > 3 && t.endsWith('s') && !t.endsWith('ss'))
          ? t.substring(0, t.length - 1)
          : t;

  static List<String> _namesOf(Service s) => [
    s.name,
    if (s.nameEn != null) s.nameEn!,
    if (s.nameSw != null) s.nameSw!,
  ];

  /// True when both strings name the same thing.
  static bool sameName(String a, String b) {
    final ta = _tokens(a);
    final tb = _tokens(b);
    if (ta.isEmpty || tb.isEmpty) return false;
    if (ta.join() == tb.join()) return true; // "a/c repair" == "ac repair"
    return (ta..sort()).join(' ') == (tb..sort()).join(' '); // word order
  }

  /// Partial match: every typed word starts a word of [name], or the typed
  /// text (ignoring spaces) starts [name].
  static bool looselyMatches(String query, String name) {
    final q = _tokens(query);
    final n = _tokens(name);
    if (q.isEmpty || n.isEmpty) return false;
    if (n.join().startsWith(q.join())) return true;
    return q.every((word) => n.any((part) => part.startsWith(word)));
  }

  /// Used to filter the chip row. Never narrower than [Service.matchesSearch].
  static bool matches(Service service, String query, String locale) =>
      service.matchesSearch(query, locale) ||
          _namesOf(service).any((n) => looselyMatches(query, n));

  /// The single service the text refers to, or null when unknown or ambiguous.
  /// An exact name always wins over partial matches.
  static Service? autoSelect(
      String query,
      List<Service> services,
      String locale,
      ) {
    final text = query.trim();
    if (text.isEmpty) return null;

    for (final s in services) {
      if (_namesOf(s).any((n) => sameName(n, text))) return s;
    }

    if (_tokens(text).join().length < 2) return null;

    final partial =
    services.where((s) => matches(s, text, locale)).take(2).toList();
    return partial.length == 1 ? partial.first : null;
  }
}