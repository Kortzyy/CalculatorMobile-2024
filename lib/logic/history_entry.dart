/// One finished calculation or conversion, for History.
class HistoryEntry {
  const HistoryEntry(this.expression, this.result);
  final String expression;
  final String result;

  @override
  bool operator ==(Object other) => other is HistoryEntry && other.expression == expression && other.result == result;

  @override
  int get hashCode => Object.hash(expression, result);

  @override
  String toString() => '$expression = $result';
}
