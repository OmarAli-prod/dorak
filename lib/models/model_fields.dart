typedef TimestampDecoder = DateTime Function(Object value);
typedef TimestampEncoder = Object Function(DateTime value);

String requiredText(Object? value, String field) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$field must be a nonempty string');
  }
  return value;
}

int positiveInt(Object? value, String field) {
  if (value is! int || value <= 0) {
    throw FormatException('$field must be a positive integer');
  }
  return value;
}

Map<String, dynamic> requiredMap(Object? value, String field) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('$field must be a map');
  }
  return value;
}

DateTime requiredTimestamp(
  Object? value,
  String field, {
  TimestampDecoder? decodeTimestamp,
}) {
  if (value == null) {
    throw FormatException('$field must be a timestamp');
  }
  if (value is DateTime && decodeTimestamp == null) return value;
  if (decodeTimestamp != null) {
    try {
      return decodeTimestamp(value);
    } on Object {
      throw FormatException('$field must be a timestamp');
    }
  }
  throw FormatException('$field must be a timestamp');
}
