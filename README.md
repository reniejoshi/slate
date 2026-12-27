# Slate

A keyboard-first Flutter desktop task workspace with a terminal-inspired interface.

## Run

Install Flutter with desktop support, then run:

```sh
flutter pub get
flutter run -d windows
```

Use `macos` or `linux` as the device on those platforms. The database is stored in the application support directory as `slate.sqlite`.

## Workspace

Capture tasks in Inbox, schedule them in Calendar, and use Today for daily focus. Projects support list, table, and board layouts with saved view configurations. Milestones track completion separately from projects. Drag tasks onto navigation items, sections, or calendar hours to change their fields.

Use Ctrl+P to search tasks, Ctrl+Shift+P for commands, and Ctrl+B to toggle the sidebar. Hover a task and press P, L, D, Shift+D, or T to edit its priority, labels, schedule, deadline, or estimate. The task menu exposes assignment and other edits. Use the play button to start a timebox and the status bar to stop it.

Preferences contains theme presets, individual hex colors, labels, and editable priority ranks. JetBrains Mono is bundled under the SIL Open Font License in `assets/fonts/OFL.txt`.

## Todoist

Enter a personal API token in Preferences and select Sync now. Synchronization uses the Todoist v1 Sync API and ignores Todoist priorities. The token is stored in the local SQLite database. Sync requires a network connection and has not been tested against a live Todoist account in this workspace.

## Development

```sh
dart run build_runner build
flutter analyze
flutter test
```

The generated Drift bindings are checked in. Tests cover task serialization, local persistence, shutdown behavior, and desktop navigation.
