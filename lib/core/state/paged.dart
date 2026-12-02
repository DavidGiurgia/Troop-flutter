import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/page.dart';

/// State of a cursor-paginated list.
class Paged<T> {
  final List<T> items;
  final String? nextCursor;
  final bool loadingMore;
  final Object? loadMoreError;

  const Paged({
    this.items = const [],
    this.nextCursor,
    this.loadingMore = false,
    this.loadMoreError,
  });

  bool get hasMore => nextCursor != null;

  Paged<T> copyWith({
    List<T>? items,
    String? Function()? nextCursor,
    bool? loadingMore,
    Object? Function()? loadMoreError,
  }) => Paged(
    items: items ?? this.items,
    nextCursor: nextCursor != null ? nextCursor() : this.nextCursor,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreError: loadMoreError != null ? loadMoreError() : this.loadMoreError,
  );
}

/// Base for paginated lists keyed by an argument (a user id, a scope...).
///
/// Subclasses implement [fetchPage]. The first page loads in [build];
/// [loadMore] appends; [refresh] reloads from the start while keeping the
/// current items on screen.
abstract class PagedNotifier<T, A>
    extends AutoDisposeFamilyAsyncNotifier<Paged<T>, A> {
  Future<PageResult<T>> fetchPage(A arg, String? cursor);

  @override
  Future<Paged<T>> build(A arg) async {
    final page = await fetchPage(arg, null);
    return Paged(items: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      current.copyWith(loadingMore: true, loadMoreError: () => null),
    );
    try {
      final page = await fetchPage(arg, current.nextCursor);
      final latest = state.valueOrNull ?? current;
      state = AsyncData(
        latest.copyWith(
          items: [...latest.items, ...page.items],
          nextCursor: () => page.nextCursor,
          loadingMore: false,
        ),
      );
    } catch (e) {
      final latest = state.valueOrNull ?? current;
      state = AsyncData(
        latest.copyWith(loadingMore: false, loadMoreError: () => e),
      );
    }
  }

  Future<void> refresh() async {
    try {
      final page = await fetchPage(arg, null);
      state = AsyncData(Paged(items: page.items, nextCursor: page.nextCursor));
    } catch (e, st) {
      if (state.valueOrNull == null) state = AsyncError(e, st);
      rethrow;
    }
  }

  void updateItems(List<T> Function(List<T> items) change) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(items: change(current.items)));
  }

  void prepend(T item) => updateItems((items) => [item, ...items]);

  void append(T item) => updateItems((items) => [...items, item]);

  void removeWhere(bool Function(T item) test) =>
      updateItems((items) => items.where((i) => !test(i)).toList());
}
