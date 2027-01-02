import 'package:todo/models/category.dart';
import 'package:todo/models/routine.dart';
import 'package:todo/providers/provider_base.dart';

class CategoryProvider extends ProviderBase<Category> {
  CategoryProvider({required super.tableName});

  @override
  Category parse(Map<String, dynamic> json) => Category.fromJson(json);

  @override
  List<Category> get items {
    var items = [...super.items];
    items.sort((a, b) => a.order.compareTo(b.order));
    return items;
  }

  Category getCategoryOrDefault(String? categoryId) {
    if (categoryId == null) return Category.defaultCategory();

    if (itemsMap.containsKey(categoryId)) {
      return itemsMap[categoryId]!;
    }

    return Category.defaultCategory();
  }

  /// [routines] by category, in category order, keeping the order they are
  /// given in within each category. Routines whose category has been deleted
  /// join the ones that never had one.
  List<(Category, List<Routine>)> groupRoutines(List<Routine> routines) {
    final groups = <String?, (Category, List<Routine>)>{};
    for (final routine in routines) {
      final category = getCategoryOrDefault(routine.categoryId);
      (groups[category.id] ??= (category, [])).$2.add(routine);
    }

    return groups.values.toList()
      ..sort((a, b) => a.$1.order.compareTo(b.$1.order));
  }
}
