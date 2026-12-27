import 'package:flutter/material.dart';

const double sideNavBarWidth = 268;

const List<({Color color, int index, IconData icon, String label})>
_headerItems = [
  (
    color: Color(0xff657b96),
    index: 3,
    icon: Icons.mail_outline,
    label: 'Inbox',
  ),
  (
    color: Color(0xff2a4137),
    index: 4,
    icon: Icons.star_outline,
    label: 'Today',
  ),
  (
    color: Color(0xffaf72b0),
    index: 5,
    icon: Icons.calendar_today_outlined,
    label: 'Scheduled',
  ),
  (
    color: Color(0xff413c3a),
    index: 6,
    icon: Icons.sell_outlined,
    label: 'Labels',
  ),
];

class SideNavBar extends StatelessWidget {
  const SideNavBar({super.key, required this.onItemTapped});

  final ValueChanged<int> onItemTapped;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: sideNavBarWidth,
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + 16,
                16,
                0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Align(
                    alignment: Alignment.center,
                    child: Text('Planner'),
                  ),
                  const SizedBox(height: 8),
                  GridView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 12,
                          mainAxisExtent: 52,
                        ),
                    children: [
                      for (final item in _headerItems)
                        _HeaderButton(
                          color: item.color,
                          onPressed: () => onItemTapped(item.index),
                          icon: item.icon,
                          label: item.label,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            for (var i = 0; i < 3; i++)
              ListTile(
                mouseCursor: SystemMouseCursors.basic,
                title: Text('Project #${i + 1}'),
                onTap: () => onItemTapped(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderButton extends StatefulWidget {
  const _HeaderButton({
    required this.color,
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final Color color;
  final VoidCallback onPressed;
  final IconData icon;
  final String label;

  @override
  State<_HeaderButton> createState() => _HeaderButtonState();
}

class _HeaderButtonState extends State<_HeaderButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Color foreground = Color.lerp(widget.color, Colors.white, 0.7)!;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: foreground.withValues(alpha: 0.6),
                    blurRadius: 5,
                    spreadRadius: 0,
                  ),
                ]
              : null,
        ),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: widget.color.withValues(alpha: 0.5),
            foregroundColor: foreground,
            overlayColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            textStyle: const TextStyle(fontSize: 12),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: _hovered
                  ? BorderSide(color: foreground, width: 1.5)
                  : BorderSide.none,
            ),
          ),
          onPressed: widget.onPressed,
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(widget.icon, size: 18, color: foreground),
                const SizedBox(height: 2),
                Text(widget.label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
