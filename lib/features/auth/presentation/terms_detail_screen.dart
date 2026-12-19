import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../settings/data/policy_documents.dart';
import '../data/consent_terms.dart';
import 'widgets/primary_button.dart';
import 'widgets/terms_widgets.dart';

/// 약관 상세 (피그마 '약관 상세 · 서비스 이용약관', '개인정보 수집·이용', '개인정보 국외 이전')
///
/// [확인]을 누르면 true를 돌려줘요. 동의 화면은 그 항목을 체크해요.
/// ←로 나가면 아무것도 돌려주지 않아요. (체크 상태 그대로)
class TermsDetailScreen extends StatelessWidget {
  const TermsDetailScreen({super.key, required this.detail});

  final ConsentDetail detail;

  @override
  Widget build(BuildContext context) {
    final description = detail.description;
    final document = detail.document;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TermsTopBar(onBack: () => Navigator.of(context).pop()),
            Expanded(
              child: Scrollbar(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    TermsStyle.sidePadding,
                    12,
                    TermsStyle.sidePadding,
                    24,
                  ),
                  children: [
                    Text(
                      detail.title,
                      style: TermsStyle.title.copyWith(fontSize: 18),
                    ),
                    if (description != null) ...[
                      const SizedBox(height: 8),
                      Text(description, style: TermsStyle.small),
                    ],
                    const SizedBox(height: 20),
                    if (document != null) _DocumentBody(document: document),
                    if (detail.rows.isNotEmpty) _Table(rows: detail.rows),
                    for (final note in detail.notes) ...[
                      const SizedBox(height: 12),
                      Text(note, style: TermsStyle.small),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TermsStyle.sidePadding,
                8,
                TermsStyle.sidePadding,
                16,
              ),
              child: PrimaryButton(
                text: '확인',
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 서비스 이용약관: 시행일 + 조항
class _DocumentBody extends StatelessWidget {
  const _DocumentBody({required this.document});

  final PolicyDocument document;

  static const _body = TextStyle(
    fontSize: 13,
    height: 1.6,
    color: AppColors.textSecondary,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          highlightBlanks('시행일: ${document.effectiveDate}', TermsStyle.small),
        ),
        for (final section in document.sections) ...[
          const SizedBox(height: 18),
          Text(
            section.title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          for (final line in section.lines)
            Padding(
              padding: EdgeInsets.only(left: 12.0 * line.indent, bottom: 4),
              // 약관 본문의 [ ]는 [설정 > 이용약관]처럼 메뉴 이름에도 쓰여서 주황색으로 칠하지 않아요.
              child: Text(line.text, style: _body),
            ),
        ],
      ],
    );
  }
}

/// 개인정보 화면의 표: 테두리 안에 '제목 | 내용' 줄이 쌓여요.
class _Table extends StatelessWidget {
  const _Table({required this.rows});

  final List<ConsentRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: TermsStyle.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: TermsStyle.line),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      rows[i].label,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      highlightBlanks(
                        rows[i].value,
                        const TextStyle(
                          fontSize: 12,
                          height: 1.6,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
