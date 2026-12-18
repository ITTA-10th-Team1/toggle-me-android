import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../mypage/presentation/widgets/my_page_top_bar.dart';
import '../data/policy_documents.dart';
import 'widgets/settings_style.dart';

/// 이용약관·개인정보 처리방침 화면. 문서만 바꿔 끼워서 같이 써요.
class PolicyScreen extends StatelessWidget {
  const PolicyScreen({super.key, required this.document});

  final PolicyDocument document;

  @override
  Widget build(BuildContext context) {
    final intro = document.intro;

    return Scaffold(
      backgroundColor: SettingsStyle.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SettingsStyle.sidePadding,
          ),
          child: Column(
            children: [
              MyPageTopBar(
                title: document.title,
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.settings);
                  }
                },
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                    decoration: SettingsStyle.card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: '시행일 ',
                            children: [
                              TextSpan(
                                text: document.effectiveDate,
                                style: const TextStyle(
                                  color: SettingsStyle.accent,
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: SettingsStyle.grayText,
                          ),
                        ),
                        if (intro != null) ...[
                          const SizedBox(height: 14),
                          Text(intro, style: _body),
                        ],
                        for (final section in document.sections)
                          _Section(section: section),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _body = TextStyle(
  fontSize: 14,
  height: 1.6,
  color: AppColors.textSecondary,
);

class _Section extends StatelessWidget {
  const _Section({required this.section});

  final PolicySection section;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          for (final line in section.lines)
            Padding(
              padding: EdgeInsets.only(left: 14.0 * line.indent, bottom: 4),
              child: Text(
                line.text,
                style: line.bold
                    ? _body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      )
                    : _body,
              ),
            ),
        ],
      ),
    );
  }
}
