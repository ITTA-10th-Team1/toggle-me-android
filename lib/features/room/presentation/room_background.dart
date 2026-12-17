import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';

/// The yard horizon sits at 406/800 of the screen, behind the room floor.
class RoomBackground extends StatelessWidget {
  const RoomBackground({
    super.key,
    required this.child,
    this.editing = false,
    this.isNight = false,
  });

  final Widget child;
  final bool editing, isNight;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.roomSky, AppColors.darkIvory],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: ClipRect(
            child: FractionallySizedBox(
              // Keep the fences below the floor in the shorter edit preview.
              alignment: Alignment.topCenter,
              heightFactor: editing ? 1.22 : 1,
              child: SvgPicture.asset(
                isNight
                    ? 'assets/room/icons/yard_night.svg'
                    : 'assets/room/icons/yard.svg',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

/// Match the fixed 45° camera to the yard artwork, independently of the
/// header, hashtags and hint. Leave space below the floor for the box.
class RoomStage extends StatelessWidget {
  const RoomStage({super.key, required this.child, this.editing = false});

  final Widget child;
  final bool editing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, viewport) {
      // The inner fence posts start at y = 522/800. At their horizontal
      // position the floor extends about 0.28 model widths below centre.
      // Reserve the hint (55), gap (12), bar (63) and bottom margin (16)
      // even when the hint is hidden, so the camera does not jump. The
      // lowest point of the box projects 0.576 widths below centre.
      final yardSpace =
          viewport.maxHeight / 2 - MediaQuery.paddingOf(context).bottom - 146;
      final homeWidth = (yardSpace / .60).clamp(
        viewport.maxHeight * .30,
        viewport.maxHeight * .44,
      );
      final width = editing
          ? math.min(viewport.maxWidth, viewport.maxHeight / 1.2)
          : math.min(
              math.max(0.0, math.min(520.0, viewport.maxWidth) - 24),
              homeWidth,
            );
      return Center(
        child: SizedBox(
          width: width,
          height: width * (editing ? 1.2 : 1.3),
          child: child,
        ),
      );
    },
  );
}
