import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/theme.dart';

class DailyTimebar extends StatefulWidget {
  const DailyTimebar({super.key});
  @override
  State<DailyTimebar> createState() => _DailyTimebarState();
}

class _DailyTimebarState extends State<DailyTimebar> {
  DateTime now = DateTime.now();
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final fraction = (now.hour * 3600 + now.minute * 60 + now.second) / 86400;
    final blocks = List.filled(20, '█').join('\n');
    final style = TextStyle(fontSize: 14, height: 1.02, color: c['accent']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DAILY TIMEBAR',
          style: TextStyle(color: c['accent'], fontSize: 12, letterSpacing: 1),
        ),
        const SizedBox(height: 16),
        Text(
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
          style: TextStyle(fontSize: 29, color: c['text']),
        ),
        const SizedBox(height: 5),
        Text(
          '${(fraction * 100).toStringAsFixed(1)}% of day',
          style: TextStyle(color: c['muted'], fontSize: 11),
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Text(
                  blocks.replaceAll('█', '░'),
                  style: style.copyWith(color: c['border']),
                ),
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: fraction),
                    duration: const Duration(seconds: 1),
                    curve: Curves.linear,
                    builder: (context, value, child) =>
                        ClipRect(clipper: _FillClipper(value), child: child),
                    child: Text(blocks, style: style),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Column(
              children: [
                for (final label in [
                  '00:00',
                  '06:00',
                  '12:00',
                  '18:00',
                  '24:00',
                ])
                  SizedBox(
                    height: 57,
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 10, color: c['muted']),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _FillClipper extends CustomClipper<Rect> {
  final double fraction;
  const _FillClipper(this.fraction);
  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width, size.height * fraction);
  @override
  bool shouldReclip(_FillClipper oldClipper) => fraction != oldClipper.fraction;
}
