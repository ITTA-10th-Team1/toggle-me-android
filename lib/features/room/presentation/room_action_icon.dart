import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';

/// The shared 46px circle used by room edit and share actions.
class RoomActionIcon extends StatelessWidget {
  const RoomActionIcon({super.key, this.edit = false});
  final bool edit;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 46,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surfaceMuted,
        shape: BoxShape.circle,
      ),
      child: edit
          ? Center(
              child: SvgPicture.asset(
                'assets/room/icons/room_edit.svg',
                width: 24,
                height: 24,
              ),
            )
          : const CustomPaint(painter: _SharePainter()),
    ),
  );
}

class _SharePainter extends CustomPainter {
  const _SharePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 46, size.height / 46);
    final paint = Paint()
      ..color = const Color(0xFF212529)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(19.4, 22), const Offset(26.6, 18.4), paint);
    canvas.drawLine(const Offset(19.4, 24), const Offset(26.6, 27.6), paint);
    for (final center in const [
      Offset(17.5, 23),
      Offset(28.5, 17.5),
      Offset(28.5, 28.5),
    ]) {
      canvas.drawCircle(center, 2, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SharePainter oldDelegate) => false;
}
