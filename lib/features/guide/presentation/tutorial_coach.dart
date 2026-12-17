import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_confirm_dialog.dart';

const _accent = AppColors.roomAccent;
const _secondary = Color(0xff919191);

Future<bool> confirmTutorialExit(BuildContext context) async {
  FocusScope.of(context).unfocus();
  return await AppConfirmDialog.show(
        context,
        title: '튜토리얼을 그만할까요?',
        message: '홈의 이용가이드에서\n언제든 다시 볼 수 있어요.',
        cancelText: '계속하기',
        confirmText: '그만하기',
      ) ??
      false;
}

class TutorialCard extends StatelessWidget {
  const TutorialCard({
    super.key,
    required this.onAction,
    this.finish = false,
    this.onSolo,
    this.onRoomEdit,
  });
  final VoidCallback? onAction;
  final VoidCallback? onSolo;
  final VoidCallback? onRoomEdit;
  final bool finish;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(18) / 18;
    Widget button(
      String label,
      VoidCallback? callback, {
      bool secondary = false,
    }) => AppButton(
      label: label,
      onPressed: callback,
      width: finish ? 218 : double.infinity,
      height: math.max(53, 28 + 24 * scale),
      horizontalPadding: 4,
      variant: secondary
          ? AppButtonVariant.secondary
          : AppButtonVariant.primary,
      backgroundColor: secondary ? AppColors.buttonSecondary : _accent,
      textStyle: AppTextStyles.head3.copyWith(
        color: secondary ? AppColors.textSecondary : AppColors.black,
      ),
    );
    return Dialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      insetPadding: const EdgeInsets.all(10),
      constraints: BoxConstraints(maxWidth: finish ? 312 : 339),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(21, finish ? 41 : 39, 21, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              finish ? '첫 취향이 담겼어요!' : '이제 같이 기록해볼까요?',
              textAlign: TextAlign.center,
              style: AppTextStyles.head2.copyWith(
                color: AppColors.black,
                fontSize: 22,
                height: finish ? 26 / 22 : 1,
                letterSpacing: -.55,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              finish
                  ? '다른 가구도 채워볼까요?\n기록할수록 내 방이 완성될 거예요!'
                  : '첫 기록을 함께 남겨봐요.\n1분이면 충분해요!',
              textAlign: TextAlign.center,
              style: AppTextStyles.body2.copyWith(
                color: _secondary,
                height: finish ? 20 / 16 : 22 / 16,
              ),
            ),
            SizedBox(height: finish ? 30 : 32),
            if (finish)
              button('내 방으로', onAction)
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final solo = button('혼자 둘러보기', onSolo, secondary: true);
                  final start = button('같이 해보기', onAction);
                  if (constraints.maxWidth < 226 * scale) {
                    return Column(
                      children: [solo, const SizedBox(height: 10), start],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 145, child: solo),
                      const SizedBox(width: 10),
                      Expanded(flex: 142, child: start),
                    ],
                  );
                },
              ),
            if (onRoomEdit != null)
              TextButton(
                onPressed: onRoomEdit,
                child: const Text('방 편집 튜토리얼 다시 보기'),
              ),
          ],
        ),
      ),
    );
  }
}

class CoachStep {
  const CoachStep(
    this.number,
    this.target,
    this.message, {
    this.action,
    this.onNext,
    this.emphasis,
    this.above = false,
    this.blockTarget = false,
    this.roomEdit = false,
  });
  final int number;
  final GlobalKey target;
  final String message;
  final String? action;
  final VoidCallback? onNext;
  final String? emphasis;
  final bool above, blockTarget, roomEdit;

  double get width => roomEdit
      ? 260
      : switch (number) {
          2 => 283,
          3 || 4 || 8 => 294,
          5 => 269,
          6 || 9 || 11 => 302,
          10 => 292,
          _ => 267,
        };
  bool get rightAligned => !roomEdit && const {4, 5, 7, 8}.contains(number);
  double get radius => roomEdit
      ? 12
      : switch (number) {
          1 || 7 => 36,
          9 => 6,
          _ => 15,
        };
  EdgeInsets get highlightPadding => roomEdit
      ? const EdgeInsets.all(4)
      : switch (number) {
          3 ||
          4 ||
          6 ||
          11 => const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          8 => const EdgeInsets.all(8),
          _ => EdgeInsets.zero,
        };
}

/// Measure the real control after layout, including scrolling and keyboard changes.
class TutorialCoach extends StatefulWidget {
  const TutorialCoach({
    super.key,
    required this.child,
    this.step,
    required this.onExit,
  });
  final Widget child;
  final CoachStep? step;
  final VoidCallback onExit;
  @override
  State<TutorialCoach> createState() => _TutorialCoachState();
}

class _TutorialCoachState extends State<TutorialCoach> {
  final _stack = GlobalKey();
  Rect? _rect;
  bool _scheduled = false;
  bool _reveal = true;
  bool _asking = false;

  @override
  void didUpdateWidget(TutorialCoach oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step?.number != widget.step?.number ||
        oldWidget.step?.target != widget.step?.target) {
      _rect = null;
      _reveal = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reveal = true;
  }

  void _measure() {
    if (widget.step == null || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || widget.step == null) return;
      final target = widget.step!.target.currentContext;
      final stack = _stack.currentContext?.findRenderObject() as RenderBox?;
      final box = target?.findRenderObject() as RenderBox?;
      if (box == null || stack == null || !box.hasSize || !box.attached) return;
      final step = widget.step!;
      if (_reveal) {
        _reveal = false;
        Scrollable.ensureVisible(target!, alignment: step.above ? .85 : .08);
      }
      final bounds = box.localToGlobal(Offset.zero, ancestor: stack) & box.size;
      final rect = step.highlightPadding
          .inflateRect(bounds)
          .intersect(Offset.zero & stack.size);
      if (rect != _rect && !rect.isEmpty) setState(() => _rect = rect);
    });
  }

  Future<void> _skip() async {
    if (_asking) return;
    _asking = true;
    final quit =
        widget.step?.roomEdit == true || await confirmTutorialExit(context);
    _asking = false;
    if (mounted && quit) widget.onExit();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final rect = _rect;
    final padding = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    _measure();
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _reveal = true;
        _measure();
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) {
          _measure();
          return false;
        },
        child: Stack(
          key: _stack,
          fit: StackFit.expand,
          children: [
            widget.child,
            if (step != null && rect == null)
              const AbsorbPointer(child: SizedBox.expand()),
            if (step != null && rect != null) ...[
              ClipPath(
                clipper: _Outside(rect, step.radius),
                child: const AbsorbPointer(
                  child: ColoredBox(color: Color(0x80000000)),
                ),
              ),
              if (step.roomEdit)
                Positioned.fromRect(
                  rect: rect,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: _accent, width: 2),
                        borderRadius: BorderRadius.circular(step.radius),
                      ),
                    ),
                  ),
                ),
              if (step.blockTarget)
                Positioned.fromRect(
                  rect: rect,
                  child: const AbsorbPointer(child: SizedBox.expand()),
                ),
              CustomSingleChildLayout(
                delegate: _BubblePosition(
                  rect,
                  step,
                  padding.top,
                  math.max(keyboard, padding.bottom),
                ),
                child: _CoachCard(step: step, onSkip: _skip),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CoachCard extends StatelessWidget {
  const _CoachCard({required this.step, required this.onSkip});
  final CoachStep step;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    if (step.roomEdit) {
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Material(
              color: AppColors.white,
              elevation: 4,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${step.number}/5',
                          style: AppTextStyles.caption.copyWith(
                            color: _accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (step.onNext != null)
                          TextButton(
                            onPressed: step.onNext,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(48, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              '다음',
                              style: TextStyle(
                                fontSize: 12,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        step.message,
                        style: AppTextStyles.body2.copyWith(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Material(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14),
              child: TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  minimumSize: const Size(56, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                ),
                child: const Text('나가기 ›', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      );
    }
    final style = AppTextStyles.head3.copyWith(
      color: AppColors.black,
      fontWeight: FontWeight.w400,
      height: 24 / 18,
    );
    final bold = step.emphasis;
    final at = bold == null ? -1 : step.message.indexOf(bold);
    final message = at < 0 || bold == null
        ? Text(step.message, style: style)
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: step.message.substring(0, at)),
                TextSpan(
                  text: bold,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: step.message.substring(at + bold.length)),
              ],
            ),
            style: style,
          );
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(15),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: step.onNext,
        excludeFromSemantics: true,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(19, 9, 19, step.number == 7 ? 26 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${step.number}/11',
                    style: AppTextStyles.head3.copyWith(
                      color: _accent,
                      height: 24 / 18,
                    ),
                  ),
                  if (step.action != null)
                    Flexible(
                      child: TextButton(
                        onPressed: step.onNext,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 44),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          foregroundColor: _accent,
                        ),
                        child: Text(step.action!, style: AppTextStyles.body1),
                      ),
                    ),
                  InkWell(
                    onTap: onSkip,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        '건너뛰기',
                        style: AppTextStyles.body2.copyWith(
                          color: _secondary,
                          height: 24 / 16,
                          decoration: TextDecoration.underline,
                          decorationColor: _secondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Semantics(liveRegion: true, child: message),
            ],
          ),
        ),
      ),
    );
  }
}

class _Outside extends CustomClipper<Path> {
  const _Outside(this.rect, this.radius);
  final Rect rect;
  final double radius;
  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
  @override
  bool shouldReclip(_Outside old) => old.rect != rect || old.radius != radius;
}

class _BubblePosition extends SingleChildLayoutDelegate {
  _BubblePosition(this.rect, this.step, this.top, this.bottom);
  final Rect rect;
  final CoachStep step;
  final double top, bottom;
  double get _above => rect.top - top;
  double _below(Size size) => size.height - bottom - rect.bottom;
  static const gap = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final width = math.min(step.width, size.width - 20);
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(72, math.max(_above, _below(size)) - gap - 4),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final needed = childSize.height + gap;
    final up = step.above
        ? _above >= needed || _above > _below(size)
        : _below(size) < needed && _above > _below(size);
    final y = up ? rect.top - gap - childSize.height : rect.bottom + gap;
    return Offset(
      step.rightAligned ? size.width - childSize.width - 10 : 10,
      y.clamp(top, math.max(top, size.height - bottom - childSize.height)),
    );
  }

  @override
  bool shouldRelayout(_BubblePosition old) =>
      old.rect != rect ||
      old.step.number != step.number ||
      old.top != top ||
      old.bottom != bottom;
}
