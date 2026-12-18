import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'settings_style.dart';

/// 구역 이름 (앱 설정, 계정, 정보)
class SettingsSectionLabel extends StatelessWidget {
  const SettingsSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 24, 12, 8),
      child: Text(text, style: SettingsStyle.sectionLabel),
    );
  }
}

/// 흰 카드 안에 줄들을 넣고, 줄 사이에 얇은 선을 그어요.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: SettingsStyle.card(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 20,
                  endIndent: 20,
                  color: SettingsStyle.divider,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// 카드 안의 한 줄: 제목(+작은 설명) + 오른쪽 끝(화살표 또는 글자)
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.title,
    this.subtitle,
    this.onTap,
    this.value,
    this.titleColor,
    this.showChevron = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// 오른쪽 끝 글자 (예: 앱 버전 1.0.0). 있으면 화살표 대신 보여줘요.
  final String? value;

  /// 제목 색 (로그아웃은 주황색)
  final Color? titleColor;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final value = this.value;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: SettingsStyle.rowTitle.copyWith(color: titleColor),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle, style: SettingsStyle.rowSubtitle),
                    ],
                  ],
                ),
              ),
              if (value != null)
                Text(value, style: SettingsStyle.rowValue)
              else if (showChevron && onTap != null)
                const Icon(
                  Icons.chevron_right,
                  size: 26,
                  color: AppColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
