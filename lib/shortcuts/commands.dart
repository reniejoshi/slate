import 'package:flutter/material.dart';

class PlannerCommand {
  final String title;
  final void Function() run;
  final String section;
  final IconData icon;
  final String hint;
  const PlannerCommand(
    this.title,
    this.run, {
    this.section = 'Actions',
    this.icon = Icons.arrow_outward,
    this.hint = 'Run',
  });
}

List<PlannerCommand> navigationCommands(void Function(String) navigate) => [
  PlannerCommand(
    'Inbox',
    () => navigate('Inbox'),
    section: 'Pages',
    icon: Icons.inbox_outlined,
    hint: 'Jump to',
  ),
  PlannerCommand(
    'Today',
    () => navigate('Today'),
    section: 'Pages',
    icon: Icons.today_outlined,
    hint: 'Jump to',
  ),
  PlannerCommand(
    'Calendar',
    () => navigate('Calendar'),
    section: 'Pages',
    icon: Icons.calendar_month_outlined,
    hint: 'Jump to',
  ),
  PlannerCommand(
    'Milestones',
    () => navigate('Milestones'),
    section: 'Pages',
    icon: Icons.flag_outlined,
    hint: 'Jump to',
  ),
  PlannerCommand(
    'Log',
    () => navigate('Log'),
    section: 'Pages',
    icon: Icons.history,
    hint: 'Jump to',
  ),
  PlannerCommand(
    'Preferences',
    () => navigate('Preferences'),
    section: 'Pages',
    icon: Icons.settings_outlined,
    hint: 'Jump to',
  ),
];
