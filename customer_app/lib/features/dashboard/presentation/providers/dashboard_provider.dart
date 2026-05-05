import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/dashboard_repository.dart';
import '../../data/models.dart';

final categoriesProvider = FutureProvider<List<Category>>((ref) {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.getCategories();
});

final featuredShopsProvider = FutureProvider<List<Shop>>((ref) {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.getFeaturedShops();
});

class DashboardSearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void updateQuery(String value) => state = value;
}

final dashboardSearchProvider = NotifierProvider<DashboardSearchNotifier, String>(() {
  return DashboardSearchNotifier();
});

class DashboardCategoryNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void toggleCategory(String value) {
    if (state == value) {
      state = null;
    } else {
      state = value;
    }
  }
}

final dashboardCategoryProvider = NotifierProvider<DashboardCategoryNotifier, String?>(() {
  return DashboardCategoryNotifier();
});
