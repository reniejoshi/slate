import 'package:flutter/material.dart';

import 'anchored_menu.dart';

const projectIcons = <String, IconData>{
  'folder': Icons.folder_outlined,
  'code': Icons.code,
  'terminal': Icons.terminal,
  'work': Icons.work_outline,
  'book': Icons.menu_book_outlined,
  'star': Icons.star_outline,
  'rocket': Icons.rocket_launch_outlined,
  'build': Icons.build_outlined,
  'science': Icons.science_outlined,
  'home': Icons.home_outlined,
  'design': Icons.palette_outlined,
  'layers': Icons.layers_outlined,
  'flag': Icons.flag_outlined,
  'bug': Icons.bug_report_outlined,
  'bolt': Icons.bolt_outlined,
  'check': Icons.check_box_outlined,
};

IconData projectIcon(String? name) =>
    projectIcons[name] ?? Icons.folder_outlined;

Future<String?> pickProjectIcon(BuildContext context, Color color) =>
    showAnchoredMenu<String>(context, [
      for (final entry in projectIcons.entries)
        PopupMenuItem(
          value: entry.key,
          child: Row(
            children: [
              Icon(entry.value, color: color),
              const SizedBox(width: 12),
              Text(entry.key),
            ],
          ),
        ),
    ]);
