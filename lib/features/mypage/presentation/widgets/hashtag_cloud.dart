import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../data/hashtag_level.dart';
import '../../data/models/my_page_data.dart';
import 'my_page_style.dart';

/// 해시태그 구름: 많이 쓴 태그일수록 크고 굵게, 위치는 흩어서 보여줘요.
///
/// - 세로로는 주어진 높이 안에 줄을 나눠 담아요.
/// - 태그가 많아 화면보다 넓어지면 가로로 스크롤돼요.
///   이때 오른쪽이 흐려지고 화살표가 나와서, 더 있다는 걸 알려줘요.
class HashtagCloud extends StatefulWidget {
  const HashtagCloud({super.key, required this.tags});

  final List<TagCount> tags;

  @override
  State<HashtagCloud> createState() => _HashtagCloudState();
}

class _HashtagCloudState extends State<HashtagCloud> {
  final _scrollController = ScrollController();

  /// 오른쪽에 아직 안 보이는 태그가 있는지
  bool _hasMore = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 스크롤 위치나 크기가 바뀔 때마다, 오른쪽에 더 볼 게 있는지 확인해요.
  bool _onMetrics(ScrollMetrics metrics) {
    final hasMore = metrics.maxScrollExtent - metrics.pixels > 4;
    if (hasMore != _hasMore) {
      // 화면을 그리는 도중에 불릴 수 있어서, 다 그린 뒤에 바꿔요.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _hasMore = hasMore);
      });
    }
    return false;
  }

  void _scrollRight() {
    final position = _scrollController.position;
    _scrollController.animateTo(
      min(
        position.pixels + position.viewportDimension * 0.7,
        position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _CloudLayout.build(
          tags: widget.tags,
          height: constraints.maxHeight,
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        );

        return Stack(
          children: [
            NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) => _onMetrics(n.metrics),
              child: NotificationListener<ScrollUpdateNotification>(
                onNotification: (n) => _onMetrics(n.metrics),
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: max(layout.width, constraints.maxWidth),
                    height: constraints.maxHeight,
                    child: Stack(
                      children: [
                        for (final chip in layout.chips)
                          Positioned(
                            left: chip.left,
                            top: chip.top,
                            child: _HashtagChip(chip: chip),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_hasMore) ...[
              // 오른쪽 끝을 배경색으로 흐리게 (더 있다는 표시)
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: 56,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          MyPageStyle.background.withValues(alpha: 0),
                          MyPageStyle.background,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 4,
                top: 0,
                bottom: 0,
                child: Center(child: _MoreButton(onPressed: _scrollRight)),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// 오른쪽으로 더 보기 화살표
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 36,
      child: IconButton(
        tooltip: '해시태그 더 보기',
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.white,
          shape: const CircleBorder(
            side: BorderSide(color: MyPageStyle.chipBorder),
          ),
          elevation: 2,
          shadowColor: Colors.black26,
        ),
        icon: const Icon(
          Icons.chevron_right,
          size: 22,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _HashtagChip extends StatelessWidget {
  const _HashtagChip({required this.chip});

  final _PlacedChip chip;

  @override
  Widget build(BuildContext context) {
    final look = chip.look;
    return Container(
      key: ValueKey('cloud_tag_${chip.tag.name}'),
      width: chip.width,
      height: chip.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(chip.height / 2),
        border: Border.all(color: look.borderColor, width: look.borderWidth),
        boxShadow: look.hasShadow
            ? const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Text('#${chip.tag.name}', style: look.textStyle, maxLines: 1),
    );
  }
}

/// 단계별 태그 모양 (글자 크기·굵기·색, 안쪽 여백, 테두리)
class _ChipLook {
  const _ChipLook({
    required this.fontSize,
    required this.fontWeight,
    required this.horizontalPadding,
    required this.verticalPadding,
    this.color = AppColors.textPrimary,
    this.borderColor = MyPageStyle.chipBorder,
    this.borderWidth = 1,
    this.hasShadow = false,
  });

  final double fontSize;
  final FontWeight fontWeight;
  final double horizontalPadding;
  final double verticalPadding;
  final Color color;
  final Color borderColor;
  final double borderWidth;
  final bool hasShadow;

  TextStyle get textStyle => TextStyle(
    fontFamily: 'Pretendard',
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: 1.2,
  );

  /// 1단계(가장 적게 씀) ~ 5단계(가장 많이 씀)
  static const _byLevel = [
    _ChipLook(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      horizontalPadding: 14,
      verticalPadding: 8,
      color: MyPageStyle.grayText,
    ),
    _ChipLook(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      horizontalPadding: 16,
      verticalPadding: 9,
    ),
    _ChipLook(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      horizontalPadding: 18,
      verticalPadding: 10,
    ),
    _ChipLook(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      horizontalPadding: 20,
      verticalPadding: 12,
    ),
    _ChipLook(
      fontSize: 24,
      fontWeight: FontWeight.w800,
      horizontalPadding: 26,
      verticalPadding: 14,
      borderColor: MyPageStyle.strongChipBorder,
      borderWidth: 2,
      hasShadow: true,
    ),
  ];

  static _ChipLook of(int level) =>
      _byLevel[(level - 1).clamp(0, _byLevel.length - 1)];
}

/// 자리가 정해진 태그 하나
class _PlacedChip {
  const _PlacedChip({
    required this.tag,
    required this.look,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final TagCount tag;
  final _ChipLook look;
  final double left;
  final double top;
  final double width;
  final double height;
}

/// 태그들의 자리를 계산해요.
///
/// 방법: 높이에 맞춰 줄 수를 정하고, 태그를 섞어서 줄마다 차례로 나눠 담아요.
/// 줄 시작 위치와 태그 사이 간격, 위아래 위치를 조금씩 다르게 줘서 흩어져 보여요.
/// 태그 이름으로 만든 고정 숫자(seed)를 쓰기 때문에, 같은 태그면 늘 같은 배치예요.
class _CloudLayout {
  const _CloudLayout(this.chips, this.width);

  final List<_PlacedChip> chips;
  final double width;

  /// 한 줄 높이 (가장 큰 태그 + 위아래 여유)
  static const _rowHeight = 64.0;
  static const _edgePadding = 8.0;

  static _CloudLayout build({
    required List<TagCount> tags,
    required double height,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    if (tags.isEmpty || !height.isFinite || height <= 0) {
      return const _CloudLayout([], 0);
    }

    final levels = HashtagLevel.forTags(tags);
    final seed = tags.fold<int>(
      tags.length,
      (sum, tag) =>
          (sum * 31 + tag.name.codeUnits.fold<int>(0, (a, b) => a + b)) &
          0x7fffffff,
    );
    final random = Random(seed);

    final rowCount = max(1, min((height / _rowHeight).floor(), tags.length));
    final rowHeight = height / rowCount;

    // 큰 태그가 한 줄에 몰리지 않게 섞어요.
    final shuffled = [...tags]..shuffle(random);

    // 줄마다 왼쪽에서 어디까지 찼는지
    final rowRight = List<double>.generate(
      rowCount,
      (_) => _edgePadding + random.nextDouble() * 36,
    );

    final chips = <_PlacedChip>[];
    for (var i = 0; i < shuffled.length; i++) {
      final tag = shuffled[i];
      final look = _ChipLook.of(levels[tag.name] ?? HashtagLevel.even);

      final painter = TextPainter(
        text: TextSpan(text: '#${tag.name}', style: look.textStyle),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      // 글자 너비 계산이 조금 달라도 잘리지 않게 2px 여유를 줘요.
      final width = painter.width + look.horizontalPadding * 2 + 2;
      final chipHeight = min(
        painter.height + look.verticalPadding * 2,
        rowHeight,
      );
      painter.dispose();

      final row = i % rowCount;
      final left = rowRight[row];
      final spare = rowHeight - chipHeight; // 줄 안에서 위아래로 남는 공간
      final top = row * rowHeight + spare * random.nextDouble();

      chips.add(
        _PlacedChip(
          tag: tag,
          look: look,
          left: left,
          top: top,
          width: width,
          height: chipHeight,
        ),
      );
      rowRight[row] = left + width + 10 + random.nextDouble() * 26;
    }

    final contentRight = chips
        .map((chip) => chip.left + chip.width)
        .fold<double>(0, max);
    return _CloudLayout(chips, contentRight + _edgePadding);
  }
}
