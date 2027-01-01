import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_vector_icons/flutter_vector_icons.dart';
import 'package:provider/provider.dart';
import 'package:todo/celebration/celebration_screen.dart';
import 'package:todo/dev/test_data.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/providers/task_provider.dart';
import 'package:todo/screens/categories_screen.dart';
import 'package:todo/screens/export_json_screen.dart';
import 'package:todo/screens/import_json_screen.dart';

class SettingsScreen extends StatelessWidget {
  static const String routeName = '/settings';

  /// Whether to offer the options meant for development. Defaults to true in
  /// the dev flavor only.
  final bool? showDevOptions;

  const SettingsScreen({super.key, this.showDevOptions});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                _buildCategoriesTile(context),
                _buildCelebrationTile(context),
                _buildJsonExportTile(context),
                _buildJsonImportTile(context),
                if (showDevOptions ?? appFlavor == 'dev')
                  _buildResetTestDataTile(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoriesTile(BuildContext context) => ListTile(
    leading: const Icon(Icons.category),
    title: const Text("Categories"),
    //subtitle: Text(""),
    //isThreeLine: true,
    onTap: () => Navigator.of(context).pushNamed(CategoriesScreen.routeName),
  );

  Widget _buildCelebrationTile(BuildContext context) => ListTile(
    leading: const Icon(Icons.celebration),
    title: const Text("Completion animation"),
    subtitle: const Text("Tune the line that runs to completed tasks"),
    onTap: () => Navigator.of(context).pushNamed(CelebrationScreen.routeName),
  );

  Widget _buildJsonExportTile(BuildContext context) => ListTile(
    leading: const Icon(Entypo.arrow_bold_up),
    title: const Text("Export JSON"),
    onTap: () => Navigator.of(context).pushNamed(ExportJsonPage.routeName),
  );

  Widget _buildJsonImportTile(BuildContext context) => ListTile(
    leading: const Icon(Entypo.arrow_bold_down),
    title: const Text("Import JSON"),
    onTap: () => Navigator.of(context).pushNamed(ImportJsonScreen.routeName),
  );

  Widget _buildResetTestDataTile(BuildContext context) => ListTile(
    leading: const Icon(Icons.restart_alt),
    title: const Text("Reset test data"),
    subtitle: const Text("Dev only. Replaces all tasks and routines"),
    onTap: () => _resetTestData(context),
  );

  Future<void> _resetTestData(BuildContext context) async {
    final tasks = context.read<TaskProvider>();
    final routines = context.read<RoutineProvider>();
    final categories = context.read<CategoryProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Reset test data?"),
            content: const Text(
              "All tasks, routines and categories will be deleted and "
              "replaced with test data.",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text("CANCEL"),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text("RESET"),
              ),
            ],
          ),
    );
    if (confirmed != true) return;

    await resetTestData(
      tasks: tasks,
      routines: routines,
      categories: categories,
    );
    messenger.showSnackBar(const SnackBar(content: Text("Test data reset")));
  }
}
