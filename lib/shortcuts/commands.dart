class PlannerCommand {
  final String title;
  final void Function() run;
  const PlannerCommand(this.title, this.run);
}

List<PlannerCommand> navigationCommands(void Function(String) navigate) => [
  for (final name in [
    'Inbox',
    'Today',
    'Calendar',
    'Milestones',
    'Log',
    'Preferences',
  ])
    PlannerCommand('Go to $name', () => navigate(name)),
];
