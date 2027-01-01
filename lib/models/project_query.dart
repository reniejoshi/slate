class ProjectQuery {
  final String source;
  const ProjectQuery(this.source);

  static final _tokens = RegExp(
    r'''(-?)(?:([\w-]+):)?(?:"([^"]*)"|'([^']*)'|(\S+))''',
  );

  Iterable<({bool negative, String? field, String value})> get terms sync* {
    for (final match in _tokens.allMatches(source)) {
      yield (
        negative: match.group(1) == '-',
        field: match.group(2)?.toLowerCase(),
        value: (match.group(3) ?? match.group(4) ?? match.group(5)!)
            .toLowerCase(),
      );
    }
  }

  bool get includesClosed => terms.any(
    (term) =>
        !term.negative &&
        term.field == 'is' &&
        term.value.split(',').any(['closed', 'completed', 'done'].contains),
  );

  bool matchesRange(String value, List<String> values) {
    final operator = RegExp(r'^(>=|<=|>|<)').firstMatch(value)?.group(0);
    final range = value.split('..');
    if (operator == null && range.length != 2) return false;
    num? number(String input) {
      final normalized = input.replaceFirst('@today', dateForToday());
      return num.tryParse(normalized) ??
          DateTime.tryParse(normalized)?.millisecondsSinceEpoch;
    }

    final lower = number(
      operator == null ? range.first : value.substring(operator.length),
    );
    final upper = range.length == 2 ? number(range.last) : null;
    if (lower == null || (operator == null && upper == null)) return false;
    return values.any((entry) {
      final current = number(entry);
      if (current == null) return false;
      return switch (operator) {
        '>=' => current >= lower,
        '<=' => current <= lower,
        '>' => current > lower,
        '<' => current < lower,
        _ => current >= lower && current <= upper!,
      };
    });
  }

  String dateForToday() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  bool matches(Map<String, List<String>> fields) {
    for (final term in terms) {
      final field = term.field;
      final value = term.value;
      bool match;
      if (field == 'has' || field == 'no') {
        final present = fields[value]?.any((v) => v.isNotEmpty) ?? false;
        match = field == 'has' ? present : !present;
      } else if (field == null) {
        match = (fields['title'] ?? []).any(
          (text) => text
              .toLowerCase()
              .split(RegExp(r'\s+'))
              .any((word) => word.startsWith(value)),
        );
      } else {
        final values = fields[field] ?? const <String>[];
        match =
            (['date', 'deadline', 'estimate'].contains(field) &&
                matchesRange(value, values)) ||
            value
                .split(',')
                .any(
                  (candidate) =>
                      values.any((v) => v.toLowerCase() == candidate),
                );
      }
      if (term.negative ? match : !match) return false;
    }
    return true;
  }
}
