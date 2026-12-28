import 'dart:math' as math;

import 'package:flutter/material.dart';

class ProxCircleFace extends StatelessWidget {
  const ProxCircleFace({
    super.key,
    required this.phase,
    required this.label,
    required this.accent,
    this.subtitle,
    this.off = false,
    this.beaconIcon,
    this.overlays = const [],
  });

  const ProxCircleFace.icebreaker({Key? key, required double phase})
    : this(
        key: key,
        phase: phase,
        label: 'ICEBREAKER',
        accent: icebreakerAccent,
        beaconIcon: Icons.waving_hand_outlined,
      );

  static const icebreakerAccent = Color(0xFFB69AFF);

  final double phase;
  final String label;
  final Color accent;
  final String? subtitle;
  final bool off;
  final IconData? beaconIcon;
  final List<Widget> overlays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final angle = phase * 2 * math.pi;
    final pulse = off ? 0.0 : 0.68 + 0.32 * math.sin(angle).abs();
    return Container(
      width: 178,
      height: 178,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: 4),
        gradient: RadialGradient(
          colors: [
            cs.surface.withValues(alpha: 0.82),
            cs.surface.withValues(alpha: 0.42),
          ],
        ),
        boxShadow: [
          if (!off)
            BoxShadow(
              color: accent.withValues(alpha: 0.34),
              blurRadius: 30,
              spreadRadius: 3,
            ),
        ],
      ),
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF35A4FF)
                            .withValues(alpha: pulse * 0.75),
                        blurRadius: 28,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: ColorFiltered(
                      colorFilter: ColorFilter.matrix(<double>[
                        0,
                        0,
                        0,
                        0,
                        255,
                        0,
                        0,
                        0,
                        0,
                        255,
                        0,
                        0,
                        0,
                        0,
                        255,
                        0.596,
                        2.002,
                        0.202,
                        0,
                        -180,
                      ]),
                      child: Image(
                        image: AssetImage('img/prox-logo-new-lettering.png'),
                        width: 92,
                        height: 92,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: accent.withValues(alpha: 0.92),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: cs.onSurface.withValues(alpha: 0.78),
                    ),
                  ),
              ],
            ),
          ),
          if (!off)
            Positioned.fill(
              child: Transform.rotate(
                angle: angle,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.only(top: beaconIcon == null ? 14 : 0),
                    child: beaconIcon != null
                        ? FractionalTranslation(
                            translation: const Offset(0, -0.5),
                            child: Transform.rotate(
                              angle: -angle,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    beaconIcon,
                                    color: Colors.black87,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: 0.92),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.7),
                                  blurRadius: 12,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ...overlays,
        ],
      ),
    );
  }
}
