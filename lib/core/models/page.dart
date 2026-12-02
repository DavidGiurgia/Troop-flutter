import 'package:zic_flutter/core/models/json.dart';

/// One page of a cursor-paginated list.
class PageResult<T> {
  final List<T> items;
  final String? nextCursor;

  const PageResult(this.items, this.nextCursor);

  factory PageResult.fromJson(Json json, T Function(Json) fromJson) =>
      PageResult(
        parseList(json['items'], fromJson),
        json['nextCursor'] as String?,
      );
}
