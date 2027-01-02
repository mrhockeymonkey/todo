import 'package:flutter/material.dart';
import 'package:todo/icons/icon_catalog.g.dart';

/// Searches every icon, grouped by provider. Pops with the chosen icon's name,
/// as "Provider/name".
class IconSearchScreen extends StatefulWidget {
  /// The icon to highlight.
  final IconData? selected;
  final Color color;

  const IconSearchScreen({super.key, this.selected, required this.color});

  @override
  State<IconSearchScreen> createState() => _IconSearchScreenState();
}

class _IconSearchScreenState extends State<IconSearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final words = _query.toLowerCase().split(RegExp(r'[\s_-]+'));
    final groups = [
      for (final provider in iconCatalog.entries)
        (
          provider.key,
          provider.value.entries.where((icon) {
            final name = icon.key.toLowerCase();
            return words.every(name.contains);
          }).toList(),
        ),
    ].where((group) => group.$2.isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          autocorrect: false,
          decoration: const InputDecoration(
            hintText: 'Search icons',
            border: InputBorder.none,
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
      ),
      body:
          groups.isEmpty
              ? const Center(child: Text('No icons found'))
              : CustomScrollView(
                // A new search starts from the top.
                key: ValueKey(_query),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  for (final (provider, icons) in groups)
                    SliverMainAxisGroup(
                      slivers: [
                        PinnedHeaderSliver(
                          child: _buildHeader(provider, icons.length),
                        ),
                        SliverGrid.builder(
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 90,
                              ),
                          itemCount: icons.length,
                          itemBuilder:
                              (context, index) => _buildIcon(
                                provider,
                                icons[index].key,
                                icons[index].value,
                              ),
                        ),
                      ],
                    ),
                ],
              ),
    );
  }

  Widget _buildHeader(String provider, int count) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        '$provider ($count)',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    ),
  );

  Widget _buildIcon(String provider, String name, IconData icon) {
    final selected = icon == widget.selected;

    return InkWell(
      onTap: () => Navigator.of(context).pop('$provider/$name'),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: selected ? widget.color : null),
            const SizedBox(height: 4),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: selected ? widget.color : null,
                fontWeight: selected ? FontWeight.bold : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
