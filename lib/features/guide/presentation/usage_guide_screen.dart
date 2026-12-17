import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_notice.dart';
import 'tutorial_coach.dart';

const _orange = AppColors.roomAccent;
const _chipBorder = Color(0xFFFD8E51);
const _ink = AppColors.textPrimary;

Future<void> showUsageGuide(
  BuildContext context, {
  Future<void> Function()? onComplete,
  VoidCallback? onStart,
  VoidCallback? onRoomEdit,
  String nickname = 'OO',
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0x4d000000),
  useSafeArea: false,
  builder: (_) => UsageGuideScreen(
    onComplete: onComplete,
    onStart: onStart,
    onRoomEdit: onRoomEdit,
    nickname: nickname,
  ),
);

class UsageGuideScreen extends StatefulWidget {
  const UsageGuideScreen({
    super.key,
    this.onComplete,
    this.onStart,
    this.onRoomEdit,
    this.nickname = 'OO',
  });
  final Future<void> Function()? onComplete;
  final String nickname;
  final VoidCallback? onStart;
  final VoidCallback? onRoomEdit;
  @override
  State<UsageGuideScreen> createState() => _UsageGuideScreenState();
}

class _UsageGuideScreenState extends State<UsageGuideScreen> {
  int page = 0;
  bool saving = false;
  static const titles = [
    '좋아하는 것들로 채우는 나만의 공간',
    '카테고리별로 취향을 모아보세요',
    '쌓인 기록 속에서 나의 취향을 발견해요',
    '친구와 취향을 공유해요',
  ];
  static const descriptions = [
    '‘토글미’는 내가 좋아하는 것들을 모아\n세상에 하나뿐인 나만의 방을 만드는 공간이에요.',
    '음식, 패션, 영화 등 카테고리별로 나뉜 가구에\n내가 좋아하는 것들을 기록해보세요.\n하나씩 채울수록 나만의 방이 완성돼요!',
    '내가 모은 기록들을 AI가 분석해\n나만의 취향과 특징을 알려 줄 거예요.',
    '지금까지 모은 나의 취향 해시태그를\n친구에게 공유할 수 있어요.',
  ];

  Future<void> next() async {
    if (saving) return;
    if (page < titles.length - 1 ||
        (page == titles.length - 1 && widget.onStart != null)) {
      setState(() => page++);
      return;
    }
    setState(() => saving = true);
    try {
      await widget.onComplete?.call();
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) showAppNotice(context, '완료 정보를 저장하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: page == titles.length
        ? TutorialCard(
            onAction: saving
                ? null
                : () {
                    if (saving) return;
                    setState(() => saving = true);
                    Navigator.of(context).pop();
                    widget.onStart!();
                  },
            onSolo: saving ? null : next,
            onRoomEdit: saving || widget.onRoomEdit == null
                ? null
                : () {
                    Navigator.of(context).pop();
                    widget.onRoomEdit!();
                  },
          )
        : Material(
            type: MaterialType.transparency,
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = math.min(
                    339.0,
                    math.max(0.0, constraints.maxWidth - 16),
                  );
                  const height = 590.0;
                  return Center(
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: SizedBox(
                            width: width,
                            height: height,
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFFFFAF82),
                                    Color(0xFFFFF9F0),
                                    Colors.white,
                                    Colors.white,
                                  ],
                                  stops: [0, 0.59, 0.646, 1],
                                ),
                              ),
                              child: Column(
                                children: [
                                  SizedBox(
                                    height: 42,
                                    child: Center(
                                      child: Semantics(
                                        label:
                                            '이용가이드 ${page + 1} / ${titles.length}',
                                        liveRegion: true,
                                        child: ExcludeSemantics(
                                          child: SizedBox(
                                            width: math.min(291, width - 32),
                                            child: Row(
                                              children: List.generate(
                                                titles.length,
                                                (i) => Expanded(
                                                  child: Padding(
                                                    padding: EdgeInsets.only(
                                                      right:
                                                          i == titles.length - 1
                                                          ? 0
                                                          : 4,
                                                    ),
                                                    child: Container(
                                                      height: 4,
                                                      decoration: BoxDecoration(
                                                        color: i == page
                                                            ? _orange
                                                            : Colors.white,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              2,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        18,
                                        8,
                                        18,
                                        16,
                                      ),
                                      child: Center(
                                        child: _GuideArtwork(
                                          page: page,
                                          nickname: widget.nickname,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          titles[page],
                                          textAlign: TextAlign.center,
                                          style: AppTextStyles.head2.copyWith(
                                            color: Colors.black,
                                            fontWeight: FontWeight.w700,
                                            height: 1.1,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        _GuideDescription(
                                          text: descriptions[page],
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    height: const [
                                      40.0,
                                      32.0,
                                      43.0,
                                      44.0,
                                    ][page],
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (page > 0) ...[
                                        SizedBox(
                                          width: 53,
                                          height: 53,
                                          child: OutlinedButton(
                                            onPressed: saving
                                                ? null
                                                : () => setState(() => page--),
                                            style: OutlinedButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              backgroundColor: const Color(
                                                0xFFF5F5F5,
                                              ),
                                              foregroundColor: const Color(
                                                0xFF545454,
                                              ),
                                              side: const BorderSide(
                                                color: AppColors.border,
                                              ),
                                              shape: const CircleBorder(),
                                            ),
                                            child: const Tooltip(
                                              message: '이전',
                                              child: Icon(
                                                Icons.arrow_back,
                                                size: 24,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 29),
                                      ],
                                      AppButton(
                                        label: page == titles.length - 1
                                            ? '이해했어요'
                                            : '다음',
                                        variant: AppButtonVariant.login,
                                        width: 157,
                                        isLoading: saving,
                                        disabledBackgroundColor: _ink,
                                        horizontalPadding: 4,
                                        onPressed: next,
                                        textStyle: AppTextStyles.head3.copyWith(
                                          color: Colors.white,
                                          height: 21 / 18,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 36),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
  );
}

class _GuideArtwork extends StatelessWidget {
  const _GuideArtwork({required this.page, required this.nickname});
  final int page;
  final String nickname;
  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Semantics(
      image: true,
      label: const [
        '나만의 방 예시',
        '가구 카테고리별 기록 예시',
        '기록을 분석해 취향 태그를 만드는 예시',
        '취향 해시태그 공유 예시',
      ][page],
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: 303,
            height: 300,
            child: switch (page) {
              0 => Align(
                alignment: const Alignment(0, -.40),
                child: SizedBox(
                  width: 254,
                  height: 215,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        left: -15,
                        top: -29,
                        width: 284,
                        height: 284,
                        child: Image.asset(
                          'assets/guide/hero_image_room.png',
                          cacheWidth: 852,
                        ),
                      ),
                      const Positioned(
                        left: 82,
                        top: 86,
                        width: 11,
                        height: 12,
                        child: ColoredBox(color: Color(0xfff3da97)),
                      ),
                      const Positioned(
                        left: 207,
                        top: 105,
                        width: 8,
                        height: 7,
                        child: ColoredBox(color: Color(0xffd2a24e)),
                      ),
                    ],
                  ),
                ),
              ),
              1 => Transform.translate(
                offset: const Offset(0, 3),
                child: const _CategoryArt(),
              ),
              2 => Transform.translate(
                offset: const Offset(0, -16),
                child: const _AnalysisArt(),
              ),
              _ => Transform.translate(
                offset: const Offset(0, -29),
                child: _ShareArt(nickname: nickname),
              ),
            },
          ),
        ),
      ),
    ),
  );
}

class _CategoryArt extends StatelessWidget {
  const _CategoryArt();
  Widget card(String label, String? image) => Container(
    width: 90,
    height: 90,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Column(
      mainAxisAlignment: image == null
          ? MainAxisAlignment.end
          : MainAxisAlignment.center,
      children: [
        if (image != null)
          Image.asset(
            image,
            width: image.contains("mirror") ? 32 : 35,
            height: 48,
            fit: BoxFit.contain,
          ),
        const SizedBox(height: 5),
        Text(label, style: AppTextStyles.body2.copyWith(color: Colors.black)),
        if (image == null) const SizedBox(height: 5),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.hardEdge,
    children: [
      Positioned(
        left: 0,
        top: -64,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white],
            stops: [.70, 1],
          ).createShader(rect),
          child: card('책상', 'assets/guide/desk2.png'),
        ),
      ),
      Positioned(
        left: 0,
        top: 40,
        child: card('거울', 'assets/guide/mirror_side1.png'),
      ),
      Positioned(
        left: 0,
        top: 144,
        child: card('냉장고', 'assets/guide/refrigerator_side1.png'),
      ),
      Positioned(
        left: 87,
        top: 186,
        child: RotatedBox(
          quarterTurns: 2,
          child: Image.asset(
            'assets/guide/arrow67.png',
            width: 23.22,
            height: 5.33,
          ),
        ),
      ),
      Positioned(
        left: 109,
        top: 137,
        child: RotatedBox(
          quarterTurns: 3,
          child: SvgPicture.asset('assets/guide/line6.svg'),
        ),
      ),
      Positioned(
        left: 109,
        top: 137,
        child: RotatedBox(
          quarterTurns: 2,
          child: SvgPicture.asset('assets/guide/line7.svg'),
        ),
      ),
      Positioned(
        left: 130,
        top: 37,
        child: Container(
          width: 160,
          height: 197,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Pill(text: '음식', filled: true, width: 84),
              const SizedBox(height: 10),
              for (final text in ['떡볶이', '딸기 케이크', '아메리카노'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.favorite_border,
                        color: _orange,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        text,
                        style: AppTextStyles.body2.copyWith(
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              const Spacer(),
              Container(
                height: 33,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFF767676)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgPicture.asset('assets/guide/add_round_light.svg'),
                      const SizedBox(width: 5),
                      Text(
                        '기록하기',
                        style: AppTextStyles.body2.copyWith(
                          color: const Color(0xFF767676),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _AnalysisArt extends StatelessWidget {
  const _AnalysisArt();
  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Pill(text: '딸기 케이크', heart: true),
          SizedBox(width: 14),
          _Pill(text: 'LP플레이어', heart: true),
        ],
      ),
      const SizedBox(height: 6),
      const _Pill(text: '아이언맨', heart: true),
      SizedBox(
        height: 18,
        child: OverflowBox(
          maxHeight: 120,
          alignment: Alignment.topCenter,
          child: RotatedBox(
            quarterTurns: 1,
            child: Image.asset(
              'assets/guide/arrow68.png',
              width: 119.22,
              height: 5.33,
            ),
          ),
        ),
      ),
      Stack(
        alignment: Alignment.center,
        children: [
          SvgPicture.asset('assets/guide/ellipse69.svg'),
          SizedBox(
            width: 86,
            height: 86,

            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  'assets/guide/sparkles.svg',
                  width: 28,
                  height: 26,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 5),
                Text(
                  'AI 분석',
                  style: AppTextStyles.body2.copyWith(color: Colors.black),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      const _Pill(text: '#마블영화', outlined: true),
      const SizedBox(height: 6),
      const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Pill(text: '#과일디저트', outlined: true),
          SizedBox(width: 14),
          _Pill(text: '#빈티지감성', outlined: true),
        ],
      ),
    ],
  );
}

class _ShareArt extends StatelessWidget {
  const _ShareArt({required this.nickname});
  final String nickname;
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 291,
      height: 238,
      padding: const EdgeInsets.fromLTRB(14, 21, 22, 20),
      decoration: BoxDecoration(
        color: const Color(0x24ea7f44),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 20, 10, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$nickname님의 취향',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body2.copyWith(color: Colors.black),
                  ),
                  const SizedBox(height: 16),
                  for (final text in ['#마블영화', '#과일디저트', '#빈티지감성'])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _Pill(text: text, outlined: true),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 23),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 55,
                height: 55,
                decoration: const BoxDecoration(
                  color: _orange,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.share_outlined,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '공유하기',
                style: AppTextStyles.body2.copyWith(color: Colors.black),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    this.heart = false,
    this.outlined = false,
    this.filled = false,
    this.width,
  });
  final String text;
  final bool heart, outlined, filled;
  final double? width;
  @override
  Widget build(BuildContext context) => Container(
    width:
        width ??
        (text == '아이언맨' || text == '#마블영화'
            ? 108
            : text == 'LP플레이어'
            ? 128
            : 120),
    constraints: const BoxConstraints(minHeight: 34),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: filled
          ? _orange
          : outlined
          ? const Color(0xFFFFE8DC)
          : const Color(0xFFFFF9F0),
      border: outlined ? Border.all(color: _chipBorder) : null,
      borderRadius: BorderRadius.circular(200),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (heart) ...[
          const Icon(Icons.favorite_border, size: 14, color: _orange),
          const SizedBox(width: 7),
        ],
        Text(
          text,
          style: AppTextStyles.body2.copyWith(
            color: filled ? Colors.white : Colors.black,
            height: 1.125,
          ),
        ),
      ],
    ),
  );
}

/// Preserve the designer's explicit lines at standard text size. Larger system
/// text keeps normal wrapping so accessibility settings remain useful.
class _GuideDescription extends StatelessWidget {
  const _GuideDescription({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.body2.copyWith(
      color: Colors.black,
      height: 1.375,
    );
    if (MediaQuery.textScalerOf(context).scale(16) > 16) {
      return Text(text, textAlign: TextAlign.center, style: style);
    }
    return SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            for (final line in text.split('\n')) Text(line, style: style),
          ],
        ),
      ),
    );
  }
}
