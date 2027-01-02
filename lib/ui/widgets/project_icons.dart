import 'package:flutter/material.dart';

import 'anchored_menu.dart';

const projectIcons = <String, IconData>{
  // Row 1: General & Core
  'folder': Icons.folder_outlined,
  'home': Icons.home_outlined,
  'star': Icons.star_outline,
  'flag': Icons.flag_outlined,
  'bolt': Icons.bolt_outlined,
  'rocket': Icons.rocket_launch_outlined,

  // Row 2: Planning & Productivity
  'checklist': Icons.checklist_outlined,
  'check': Icons.check_box_outlined,
  'calendar': Icons.calendar_today_outlined,
  'work': Icons.work_outline,
  'chart': Icons.insert_chart_outlined,
  'layers': Icons.layers_outlined,

  // Row 3: Code, Tech & Engineering
  'code': Icons.code,
  'terminal': Icons.terminal,
  'bug': Icons.bug_report_outlined,
  'build': Icons.build_outlined,
  'memory': Icons.memory_outlined,
  'extension': Icons.extension_outlined,

  // Row 4: School & Learning
  'school': Icons.school_outlined,
  'book': Icons.menu_book_outlined,
  'science': Icons.science_outlined,
  'calculate': Icons.calculate_outlined,
  'notes': Icons.description_outlined,
  'language': Icons.translate_outlined,

  // Row 5: Communication & Media
  'chat': Icons.chat_outlined,
  'email': Icons.email_outlined,
  'phone': Icons.phone_outlined,
  'camera': Icons.camera_alt_outlined,
  'design': Icons.palette_outlined,
  'music': Icons.music_note_outlined,

  // Row 6: Lifestyle & Personal
  'fitness': Icons.fitness_center_outlined,
  'wallet': Icons.account_balance_wallet_outlined,
  'travel': Icons.flight_outlined,
  'paw': Icons.pets_outlined,
  'health': Icons.favorite_outline,
  'idea': Icons.lightbulb_outline,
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
