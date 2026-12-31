import 'package:flutter/material.dart';
import 'package:todo/tools/app_usage/app_usage_service.dart';

class AppUsageScreen extends StatefulWidget {
  static const String routeName = '/tools/app-usage';

  const AppUsageScreen({super.key});

  @override
  State<AppUsageScreen> createState() => _AppUsageScreenState();
}

class _AppUsageScreenState extends State<AppUsageScreen> {
  final AppUsageService _service = AppUsageService();
  late final AppLifecycleListener _lifecycle;
  AppUsageStatus? _status;
  Map<TrackedApp, Duration> _usage = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    // Permissions and durations change while we're away.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final status = await _service.getStatus();
      final usage =
          status.usageAccess
              ? await _service.getTodayUsage()
              : <TrackedApp, Duration>{};
      if (!mounted) return;
      setState(() {
        _status = status;
        _usage = usage;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = "Couldn't read app usage: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(title: const Text("App Usage")),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (_error != null) ListTile(title: Text(_error!)),
            if (status != null) ...[
              _permissionTile(
                title: "Usage access",
                purpose: "Needed to measure time in apps",
                granted: status.usageAccess,
                onEnable: _service.openUsageAccessSettings,
              ),
              _permissionTile(
                title: "Accessibility",
                purpose: "Needed for the TikTok 15 minute popup",
                granted: status.accessibility,
                onEnable: _service.openAccessibilitySettings,
              ),
              if (!status.usageAccess || !status.accessibility)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    'Seeing "Restricted setting"? Open this app\'s App info, '
                    'tap ⋮, then "Allow restricted settings".',
                  ),
                ),
              const Divider(),
              const ListTile(title: Text("Today")),
              for (final app in kTrackedApps)
                ListTile(
                  title: Text(app.name),
                  trailing: Text(
                    status.usageAccess
                        ? _format(_usage[app] ?? Duration.zero)
                        : "–",
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _permissionTile({
    required String title,
    required String purpose,
    required bool granted,
    required VoidCallback onEnable,
  }) => ListTile(
    leading: Icon(
      granted ? Icons.check_circle : Icons.error_outline,
      color: granted ? Colors.green : Colors.orange,
    ),
    title: Text(title),
    subtitle: Text(purpose),
    trailing:
        granted
            ? null
            : TextButton(onPressed: onEnable, child: const Text("Enable")),
  );

  String _format(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    if (hours > 0) return "${hours}h ${minutes}m";
    if (minutes > 0) return "${minutes}m";
    return "${duration.inSeconds}s";
  }
}
