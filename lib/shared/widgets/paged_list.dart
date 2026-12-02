import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/state/paged.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/shared/widgets/states.dart';

/// A pull-to-refresh, infinite-scroll list over a [Paged] async value.
class PagedListView<T> extends StatelessWidget {
  final AsyncValue<Paged<T>> value;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final Future<void> Function() onRefresh;
  final VoidCallback onLoadMore;
  final Widget empty;
  final Widget? header;
  final bool separated;
  final EdgeInsets padding;
  final ScrollController? controller;

  const PagedListView({
    super.key,
    required this.value,
    required this.itemBuilder,
    required this.onRefresh,
    required this.onLoadMore,
    required this.empty,
    this.header,
    this.separated = true,
    this.padding = EdgeInsets.zero,
    this.controller,
  });

  Future<void> _refresh() async {
    try {
      await onRefresh();
    } catch (_) {
      // The list keeps showing what it had.
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = value.valueOrNull;
    if (data == null) {
      return ListView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (header != null) header!,
          if (value.hasError)
            ErrorView(error: value.error, onRetry: _refresh)
          else
            const LoadingView(),
        ],
      );
    }

    final items = data.items;
    final offset = header != null ? 1 : 0;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 800) onLoadMore();
          return false;
        },
        child: ListView.builder(
          controller: controller,
          padding: padding,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length + offset + 1,
          itemBuilder: (context, i) {
            if (header != null && i == 0) return header!;
            final index = i - offset;
            if (index == items.length) return _footer(context, data);
            final child = itemBuilder(context, items[index], index);
            if (!separated) return child;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [child, const Divider()],
            );
          },
        ),
      ),
    );
  }

  Widget _footer(BuildContext context, Paged<T> data) {
    if (data.items.isEmpty) return empty;
    if (data.loadingMore) return const LoadingView();
    if (data.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: TextButton(
            onPressed: onLoadMore,
            child: Text(
              '${errorMessage(data.loadMoreError)} · Retry',
              style: TextStyle(color: context.muted),
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 96);
  }
}
