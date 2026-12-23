/// What a text box holds: a number, or a hint or an error about it.
class ReadResult {
  const ReadResult.value(double this.value) : hint = null, error = null;
  const ReadResult.hint(String this.hint) : value = null, error = null;
  const ReadResult.error(String this.error) : value = null, hint = null;

  final double? value;
  final String? hint;
  final String? error;

  String get message => error ?? hint ?? '';
  bool get isError => error != null;
}
