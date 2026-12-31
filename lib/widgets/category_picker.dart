import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:todo/models/category.dart';
import 'package:todo/providers/category_provider.dart';

/// Asks the user to choose a category. Null if the dialog is dismissed.
Future<Category?> showCategoryPicker(BuildContext context) {
  final categories =
      Provider.of<CategoryProvider>(context, listen: false).items;

  return showDialog<Category>(
    context: context,
    builder:
        (context) => SimpleDialog(
          children: [
            for (final category in categories)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, category),
                child: Container(
                  color: category.color,
                  height: 80.0,
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  child: Row(
                    children: <Widget>[
                      Icon(category.icon, color: Colors.white),
                      const SizedBox(width: 10),
                      Text(
                        category.title,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
  );
}
