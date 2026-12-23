/// Text kept on the device between launches: the currency list, the rates
/// and the last calculator.
abstract class KeyValueStore {
  String? read(String key);
  Future<void> write(String key, String value);
}

/// A store that lasts as long as the object, for tests.
class MemoryStore implements KeyValueStore {
  final Map<String, String> data = {};

  @override
  String? read(String key) => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;
}
