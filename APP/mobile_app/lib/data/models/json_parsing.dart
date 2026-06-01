typedef JsonMap = Map<String, Object?>;

String readString(
  JsonMap json,
  String key, {
  String? defaultValue,
  bool allowEmpty = false,
}) {
  final value = json[key];
  if (value == null && defaultValue != null) {
    return defaultValue;
  }
  if (value is String && (allowEmpty || value.isNotEmpty)) {
    return value;
  }
  throw FormatException('Expected non-empty string for "$key".');
}

String readStringAlias(
  JsonMap json,
  List<String> keys, {
  String? defaultValue,
  bool allowEmpty = false,
}) {
  for (final key in keys) {
    if (json.containsKey(key)) {
      return readString(
        json,
        key,
        defaultValue: defaultValue,
        allowEmpty: allowEmpty,
      );
    }
  }
  if (defaultValue != null) {
    return defaultValue;
  }
  throw FormatException('Expected one of string keys: ${keys.join(', ')}.');
}

String? readOptionalString(JsonMap json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string or null for "$key".');
}

int readInt(
  JsonMap json,
  String key, {
  int? defaultValue,
  int? min,
  int? max,
}) {
  final value = json[key];
  if (value == null && defaultValue != null) {
    return defaultValue;
  }
  if (value is! int) {
    throw FormatException('Expected integer for "$key".');
  }
  return requireIntRange(value, key: key, min: min, max: max);
}

int? readOptionalInt(
  JsonMap json,
  String key, {
  int? min,
  int? max,
}) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! int) {
    throw FormatException('Expected integer or null for "$key".');
  }
  return requireIntRange(value, key: key, min: min, max: max);
}

bool readBool(
  JsonMap json,
  String key, {
  bool? defaultValue,
  bool? fallback,
}) {
  final value = json[key];
  final effectiveDefault = defaultValue ?? fallback;
  if (value == null && effectiveDefault != null) {
    return effectiveDefault;
  }
  if (value is bool) {
    return value;
  }
  if (value == 0) {
    return false;
  }
  if (value == 1) {
    return true;
  }
  throw FormatException('Expected boolean for "$key".');
}

bool? readOptionalBool(JsonMap json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  if (value == 0) {
    return false;
  }
  if (value == 1) {
    return true;
  }
  throw FormatException('Expected boolean or null for "$key".');
}

DateTime readDateTime(JsonMap json, String key) {
  final raw = readString(json, key);
  return parseDateTime(raw, fieldName: key);
}

DateTime? readOptionalDateTime(JsonMap json, String key) {
  final raw = readOptionalString(json, key);
  if (raw == null || raw.isEmpty) {
    return null;
  }
  return parseDateTime(raw, fieldName: key);
}

DateTime parseDateTime(String value, {String fieldName = 'datetime'}) {
  try {
    return DateTime.parse(value).toUtc();
  } on FormatException catch (error) {
    throw FormatException(
        'Expected ISO-8601 timestamp for "$fieldName".', error);
  }
}

String writeDateTime(DateTime value) => value.toUtc().toIso8601String();

JsonMap readMap(JsonMap json, String key) {
  final value = json[key];
  if (value is Map<Object?, Object?>) {
    return _stringKeyedMap(value, key);
  }
  throw FormatException('Expected object for "$key".');
}

List<JsonMap> readMapList(JsonMap json, String key) {
  final value = json[key];
  if (value == null) {
    return const [];
  }
  if (value is! List<Object?>) {
    throw FormatException('Expected list for "$key".');
  }
  return [
    for (final item in value)
      if (item is Map<Object?, Object?>)
        _stringKeyedMap(item, key)
      else
        throw FormatException('Expected object item in "$key".'),
  ];
}

int requireIntRange(
  int value, {
  required String key,
  int? min,
  int? max,
}) {
  if (min != null && value < min) {
    throw FormatException('Expected "$key" to be >= $min.');
  }
  if (max != null && value > max) {
    throw FormatException('Expected "$key" to be <= $max.');
  }
  return value;
}

String requireFrenchCardKey(String cardKey) {
  if (cardKey.isEmpty || !cardKey.endsWith('_fr')) {
    throw FormatException('card_key must be non-empty and end with _fr.');
  }
  return cardKey;
}

String requireAllowedString(
  String value, {
  required String key,
  required Set<String> allowed,
}) {
  if (!allowed.contains(value)) {
    throw FormatException(
      'Unsupported "$key" value "$value"; expected one of ${allowed.join(', ')}.',
    );
  }
  return value;
}

JsonMap withoutNulls(JsonMap json) {
  return {
    for (final entry in json.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}

JsonMap _stringKeyedMap(Map<Object?, Object?> value, String fieldName) {
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is! String) {
      throw FormatException('Expected string keys in "$fieldName".');
    }
    result[key] = entry.value;
  }
  return result;
}
