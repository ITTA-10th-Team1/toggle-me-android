import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';

/// Fixed-size Flutter controls positioned using the selected GLB node's
/// projected bounds. The transparent outline never intercepts model gestures.
class RoomEditControls extends StatefulWidget {
  const RoomEditControls({
    super.key,
    required this.bounds,
    required this.outlineKey,
    required this.rotateKey,
    required this.label,
    required this.fixed,
    required this.onCommand,
  });

  final Rect bounds;
  final Key outlineKey, rotateKey;
  final String label;
  final bool fixed;
  final void Function(String action, Offset? delta) onCommand;

  @override
  State<RoomEditControls> createState() => _RoomEditControlsState();
}

class _RoomEditControlsState extends State<RoomEditControls> {
  int? _pointer;
  Offset _origin = Offset.zero;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final normalized = widget.bounds;
      final box = Rect.fromLTRB(
        normalized.left * w,
        normalized.top * h,
        normalized.right * w,
        normalized.bottom * h,
      ).inflate(3).intersect(Rect.fromLTWH(0, 0, w, h));
      double x(double left, double width) =>
          left.clamp(0.0, math.max(0.0, w - width));
      double y(double top, double height) =>
          top.clamp(0.0, math.max(0.0, h - height));
      const tap = 44.0;
      final moveLeft = x(box.center.dx - tap / 2, tap);
      final moveTop = y(box.top - tap + 2, tap);
      final rotateLeft = box.left >= tap ? box.left - tap : box.right;
      final chipWidth = math.min(w, widget.fixed ? 110.0 : 202.0);
      return Stack(
        children: [
          Positioned.fromRect(
            rect: box,
            child: IgnorePointer(
              key: widget.outlineKey,
              child: const CustomPaint(painter: _SelectionOutline()),
            ),
          ),
          Positioned(
            left: x(rotateLeft, tap),
            top: y(box.center.dy - tap / 2, tap),
            child: Tooltip(
              key: widget.rotateKey,
              message: '가구 회전',
              child: IconButton(
                onPressed: () => widget.onCommand('rotate', null),
                style: IconButton.styleFrom(
                  foregroundColor: AppColors.roomAccent,
                  fixedSize: const Size.square(tap),
                  padding: EdgeInsets.zero,
                ),
                icon: const _ControlIcon(
                  icon: Icons.refresh_rounded,
                  filled: false,
                ),
              ),
            ),
          ),
          if (widget.fixed)
            Positioned(
              left: moveLeft,
              top: moveTop,
              child: Tooltip(
                message: '상자는 이동할 수 없어요',
                child: Semantics(
                  label: '상자 이동 잠금',
                  enabled: false,
                  child: const AbsorbPointer(
                    child: SizedBox.square(
                      dimension: tap,
                      child: Center(
                        child: _ControlIcon(
                          icon: Icons.lock_outline,
                          filled: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            Positioned(
              left: moveLeft,
              top: moveTop,
              child: Semantics(
                label: '가구 이동',
                hint: '끌어서 가구를 옮길 수 있어요',
                child: MouseRegion(
                  cursor: SystemMouseCursors.move,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (event) {
                      if (_pointer != null) return;
                      _pointer = event.pointer;
                      _origin = event.position;
                      final inStage =
                          Offset(moveLeft, moveTop) + event.localPosition;
                      widget.onCommand(
                        'handleStart',
                        Offset(inStage.dx / w, inStage.dy / h),
                      );
                    },
                    onPointerMove: (event) {
                      if (_pointer == event.pointer) {
                        widget.onCommand(
                          'handleMove',
                          event.position - _origin,
                        );
                      }
                    },
                    onPointerUp: (event) => _end(event, cancelled: false),
                    onPointerCancel: (event) => _end(event, cancelled: true),
                    child: const SizedBox.square(
                      dimension: tap,
                      child: Center(
                        child: _ControlIcon(
                          icon: Icons.open_with_rounded,
                          filled: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: x(box.center.dx - chipWidth / 2, chipWidth),
            top: y(box.bottom + 6, 26),
            width: chipWidth,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.fixed
                          ? '${widget.label} · 위치 고정'
                          : '${widget.label} · 끌어서 옮기고 ↻로 돌려요',
                      style: AppTextStyles.caption,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  void _end(PointerEvent event, {required bool cancelled}) {
    if (_pointer != event.pointer) return;
    _pointer = null;
    widget.onCommand(cancelled ? 'handleCancel' : 'handleEnd', null);
  }
}

class _ControlIcon extends StatelessWidget {
  const _ControlIcon({required this.icon, required this.filled});

  final IconData icon;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    width: filled ? 28 : 32,
    height: filled ? 28 : 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: filled ? AppColors.roomAccent : AppColors.white,
      shape: BoxShape.circle,
      border: Border.all(
        color: filled ? AppColors.white : AppColors.roomAccent,
        width: 2,
      ),
    ),
    child: Icon(
      icon,
      size: filled ? 17 : 21,
      color: filled ? AppColors.white : AppColors.roomAccent,
    ),
  );
}

class _SelectionOutline extends CustomPainter {
  const _SelectionOutline();

  @override
  void paint(Canvas canvas, Size size) {
    final border = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      border,
      Paint()..color = AppColors.roomAccent.withAlpha(20),
    );
    final path = Path()..addRRect(border);
    final stroke = Paint()
      ..color = AppColors.roomAccent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (double offset = 0; offset < metric.length; offset += 8) {
        canvas.drawPath(
          metric.extractPath(offset, math.min(offset + 5, metric.length)),
          stroke,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SelectionOutline oldDelegate) => false;
}
