import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/late_arrival/data/late_arrival_providers.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:aura_mobile/features/late_arrival/data/repositories/late_arrival_repository.dart';
import 'package:aura_mobile/features/late_arrival/presentation/providers/late_arrival_list_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

LateArrivalNoticeModel _notice(int id) => LateArrivalNoticeModel(
  id: id,
  date: '2026-07-${id.toString().padLeft(2, '0')}',
  reason: 'Alasan $id',
);

LateArrivalListModel _page(
  List<int> ids, {
  required int page,
  required bool hasMore,
}) => LateArrivalListModel(
  items: [for (final id in ids) _notice(id)],
  pagination: LateArrivalPaginationModel(
    currentPage: page,
    perPage: 2,
    total: 5,
    lastPage: 3,
    hasMore: hasMore,
  ),
);

/// Serves scripted results per page and records the requested pages.
class _FakeRepository implements LateArrivalRepository {
  _FakeRepository(this.pages);

  final Map<int, ApiResult<LateArrivalListModel>> pages;
  final List<int> requested = [];

  @override
  Future<ApiResult<LateArrivalListModel>> list({
    int? page,
    int? perPage,
  }) async {
    requested.add(page ?? 1);
    return pages[page ?? 1]!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

ProviderContainer _container(_FakeRepository repository) =>
    ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [lateArrivalRepositoryProvider.overrideWithValue(repository)],
    );

void main() {
  group('LateArrivalListNotifier', () {
    test('loads the first page', () async {
      final repository = _FakeRepository({
        1: Success(_page([12, 11], page: 1, hasMore: true)),
      });
      final container = _container(repository);
      final sub = container.listen(lateArrivalListProvider, (_, _) {});
      addTearDown(sub.close);

      final state = await container.read(lateArrivalListProvider.future);

      expect(state.items.map((n) => n.id), [12, 11]);
      expect(state.hasMore, isTrue);
      expect(repository.requested, [1]);
    });

    test('appends the next page and skips ids already shown', () async {
      final repository = _FakeRepository({
        1: Success(_page([12, 11], page: 1, hasMore: true)),
        // A new notice shifted the page boundary: 11 comes again.
        2: Success(_page([11, 10], page: 2, hasMore: false)),
      });
      final container = _container(repository);
      final sub = container.listen(lateArrivalListProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(lateArrivalListProvider.future);

      await container.read(lateArrivalListProvider.notifier).loadMore();

      final state = container.read(lateArrivalListProvider).requireValue;
      expect(state.items.map((n) => n.id), [12, 11, 10]);
      expect(state.hasMore, isFalse);
      expect(state.isLoadingMore, isFalse);
    });

    test('a failed next page keeps what is loaded', () async {
      final repository = _FakeRepository({
        1: Success(_page([12, 11], page: 1, hasMore: true)),
        2: const Failure(NetworkException()),
      });
      final container = _container(repository);
      final sub = container.listen(lateArrivalListProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(lateArrivalListProvider.future);

      await container.read(lateArrivalListProvider.notifier).loadMore();

      final state = container.read(lateArrivalListProvider).requireValue;
      expect(state.items.map((n) => n.id), [12, 11]);
      expect(state.loadMoreError, isA<NetworkException>());
      expect(state.isLoadingMore, isFalse);
    });

    test('does not request past the last page', () async {
      final repository = _FakeRepository({
        1: Success(_page([12], page: 1, hasMore: false)),
      });
      final container = _container(repository);
      final sub = container.listen(lateArrivalListProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(lateArrivalListProvider.future);

      await container.read(lateArrivalListProvider.notifier).loadMore();

      expect(repository.requested, [1]);
    });

    test('a failed first page is an error (e.g. offline)', () async {
      final repository = _FakeRepository({
        1: const Failure(NetworkException()),
      });
      final container = _container(repository);
      final sub = container.listen(lateArrivalListProvider, (_, _) {});
      addTearDown(sub.close);

      await expectLater(
        container.read(lateArrivalListProvider.future),
        throwsA(isA<NetworkException>()),
      );
    });
  });
}
