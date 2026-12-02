/// Small, forgiving JSON readers shared by the models.
typedef Json = Map<String, dynamic>;

DateTime parseDate(dynamic v) =>
    v is String ? DateTime.parse(v).toLocal() : DateTime.now();

DateTime? parseDateOrNull(dynamic v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

int parseInt(dynamic v) => v is num ? v.toInt() : 0;

double? parseDoubleOrNull(dynamic v) => v is num ? v.toDouble() : null;

List<String> parseStrings(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : const [];

List<T> parseList<T>(dynamic v, T Function(Json) fromJson) => v is List
    ? v.whereType<Map>().map((e) => fromJson(Json.from(e))).toList()
    : <T>[];

T? parseOrNull<T>(dynamic v, T Function(Json) fromJson) =>
    v is Map ? fromJson(Json.from(v)) : null;
