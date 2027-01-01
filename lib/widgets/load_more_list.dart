import 'package:flutter/material.dart';

/// Requests the next page near the bottom, including when a page is too short
/// to fill the viewport. The caller enables loading once per available page.
class LoadMoreList extends StatelessWidget {
  const LoadMoreList({
    super.key,
    required this.onLoadMore,
    required this.child,
  });

  final VoidCallback? onLoadMore;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (event) {
        if (event.depth == 0 && event.metrics.extentAfter == 0) {
          onLoadMore?.call();
        }
        return false;
      },
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (event) {
          if (event.depth == 0 && event.metrics.extentAfter < 220) {
            onLoadMore?.call();
          }
          return false;
        },
        child: child,
      ),
    );
  }
}

class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.loading,
    required this.onRetry,
  });

  final bool loading;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: loading
        ? const Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          )
        : TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Could not load more. Retry'),
          ),
  );
}
