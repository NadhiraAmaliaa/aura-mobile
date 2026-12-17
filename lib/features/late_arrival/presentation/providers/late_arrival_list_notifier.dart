import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_result.dart';
import '../../data/late_arrival_providers.dart';
import '../../data/models/late_arrival_models.dart';

part 'late_arrival_list_notifier.g.dart';

/// The intern's Izin Datang Terlambat history loaded so far.
class LateArrivalListState {
  const LateArrivalListState({
    required this.items,
    required this.pagination,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  final List<LateArrivalNoticeModel> items;
  final LateArrivalPaginationModel pagination;

  /// A next page is being fetched (the loaded items stay visible).
  final bool isLoadingMore;

  /// Why the last "load more" failed; the loaded items are kept.
  final AppException? loadMoreError;

  bool get hasMore => pagination.hasMore;

  bool get isEmpty => items.isEmpty;

  LateArrivalListState copyWith({
    List<LateArrivalNoticeModel>? items,
    LateArrivalPaginationModel? pagination,
    bool? isLoadingMore,
    AppException? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return LateArrivalListState(
      items: items ?? this.items,
      pagination: pagination ?? this.pagination,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreError: clearLoadMoreError
          ? null
          : (loadMoreError ?? this.loadMoreError),
    );
  }
}

/// A simple, online-only history of the intern's own notices (decision T4),
/// newest first. There is no local cache: today's notice for the offline lock
/// lives in the cached dashboard instead. A failed first page surfaces as an
/// error; a failed next page keeps what is loaded.
@riverpod
class LateArrivalListNotifier extends _$LateArrivalListNotifier {
  static const pageSize = 15;

  @override
  Future<LateArrivalListState> build() async {
    final page = await _fetch(1);
    return LateArrivalListState(items: page.items, pagination: page.pagination);
  }

  /// Reloads from the first page, showing a loading state.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }

  /// Appends the next page, if any.
  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    state = AsyncData(
      current.copyWith(isLoadingMore: true, clearLoadMoreError: true),
    );

    final result = await ref
        .read(lateArrivalRepositoryProvider)
        .list(page: current.pagination.currentPage + 1, perPage: pageSize);
    if (!ref.mounted) return;

    state = AsyncData(switch (result) {
      Success(:final data) => current.copyWith(
        items: _merge(current.items, data.items),
        pagination: data.pagination,
        isLoadingMore: false,
        clearLoadMoreError: true,
      ),
      Failure(:final exception) => current.copyWith(
        isLoadingMore: false,
        loadMoreError: exception,
      ),
    });
  }

  Future<LateArrivalListModel> _fetch(int page) async {
    final result = await ref
        .read(lateArrivalRepositoryProvider)
        .list(page: page, perPage: pageSize);
    return switch (result) {
      Success(:final data) => data,
      Failure(:final exception) => throw exception,
    };
  }

  /// Appends [next] to [loaded], skipping ids already shown (a page boundary
  /// can shift when a new notice is added meanwhile).
  List<LateArrivalNoticeModel> _merge(
    List<LateArrivalNoticeModel> loaded,
    List<LateArrivalNoticeModel> next,
  ) {
    final seen = {for (final notice in loaded) notice.id};
    return [...loaded, ...next.where((notice) => seen.add(notice.id))];
  }
}
