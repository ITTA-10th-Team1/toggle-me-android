import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/network/member_api.dart';
import '../../../core/widgets/app_notice.dart';
import '../../room/data/room_repository.dart';
import '../../room/domain/room_furniture_catalog.dart';
import '../data/automatic_member_profile.dart';

/// Profile and first-room submission. The walkthrough can be added separately.
class MemberSetupScreen extends StatefulWidget {
  const MemberSetupScreen({super.key, this.repository, this.autoStart = false});
  final RoomRepository? repository;

  /// Retain the manual UI, but prepare the profile and room automatically.
  final bool autoStart;
  @override
  State<MemberSetupScreen> createState() => _MemberSetupScreenState();
}

class _MemberSetupScreenState extends State<MemberSetupScreen> {
  late final repo = widget.repository ?? RoomRepository(memberApi);
  final nickname = TextEditingController();
  final handle = TextEditingController();
  final selected = <int, int>{};
  List<Map<String, dynamic>> types = [];
  bool loading = true, saving = false, needsProfile = true;
  String? error;
  MemberApiSession? _autoSession;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    nickname.dispose();
    handle.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (widget.autoStart) {
        _autoSession = await repo.api.captureSession(isActive: () => mounted);
      }
      final me = await repo.me(session: _autoSession);
      final all = await repo.list(
        '/api/v1/furniture-types',
        session: _autoSession,
      );
      final supported = <Map<String, dynamic>>[];
      final choices = <int, int>{};
      final hasDesk = all.any((type) => type['code'] == 'desk');
      for (final type in all) {
        final code = type['code'];
        final isLegacyDesk = code == 'bookshelf' && !hasDesk;
        final catalog =
            RoomFurnitureCatalog.byCode[isLegacyDesk ? 'desk' : code];
        if (catalog == null) continue;
        final variants = await repo.list(
          '/api/v1/furniture-types/${type['id']}/variants',
          session: _autoSession,
        );
        final matching = variants
            .where((variant) => variant['objectNodeName'] == catalog.node)
            .toList();
        // Some older catalogs omit the model node for their only variant.
        if (matching.isEmpty &&
            variants.length == 1 &&
            variants.single['objectNodeName'] == null) {
          matching.add(variants.single);
        }
        if (isLegacyDesk && matching.isEmpty) continue;
        if (matching.length != 1) {
          throw const MemberApiException(
            'DESIGN_SELECTION',
            '기본 가구 디자인을 확인하지 못했어요.',
          );
        }
        supported.add(type);
        choices[(type['id'] as num).toInt()] = (matching.single['id'] as num)
            .toInt();
      }
      if (!const {
        'mirror',
        'fridge',
      }.every((code) => supported.any((type) => type['code'] == code))) {
        throw const MemberApiException(
          'FURNITURE_MISSING',
          '거울·냉장고 정보를 확인하지 못했어요.',
        );
      }
      if (!mounted) return;
      setState(() {
        needsProfile = me['profileCompleted'] != true;
        nickname.text = me['nickname'] as String? ?? '';
        types = supported;
        selected
          ..clear()
          ..addAll(choices);
        loading = false;
      });
      if (widget.autoStart) await submit();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          loading = false;
        });
      }
    }
  }

  Future<void> submit() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      if (needsProfile) {
        if (widget.autoStart) {
          await AutomaticMemberProfile(_autoSession!).save(nickname.text);
        } else {
          final available = await repo.api.request(
            'GET',
            Uri(
              path: '/api/v1/members/handle-availability',
              queryParameters: {'handle': handle.text.trim()},
            ).toString(),
          );
          if (available['available'] != true) {
            final reason = available['reason'];
            throw MemberApiException('HANDLE_UNAVAILABLE', switch (reason) {
              'DUPLICATED' => '이미 사용 중인 ID예요.',
              'RESERVED' => '사용할 수 없는 ID예요.',
              _ => 'ID는 영문 소문자·숫자·밑줄 3~20자로 입력해 주세요.',
            });
          }
          await repo.api.request(
            'PATCH',
            '/api/v1/members/me/profile',
            data: {
              'nickname': nickname.text.trim(),
              'handle': handle.text.trim(),
            },
          );
        }
        if (!mounted) return;
        setState(() => needsProfile = false);
      }
      await repo.create(selected.values.toList(), session: _autoSession);
      await _autoSession?.ensureActive();
      if (mounted) context.go(AppRoutes.room);
    } catch (e) {
      if (mounted) {
        if (widget.autoStart) {
          setState(() => error = '$e');
        } else {
          showAppNotice(context, '$e');
        }
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.autoStart ? null : AppBar(title: const Text('내 방 시작하기')),
    body: loading || (widget.autoStart && error == null)
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error!, textAlign: TextAlign.center),
                TextButton(onPressed: load, child: const Text('다시 시도')),
                TextButton(
                  onPressed: () => context.go(AppRoutes.login),
                  child: const Text('로그인하기'),
                ),
              ],
            ),
          )
        : SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (needsProfile) ...[
                  TextField(
                    controller: nickname,
                    enabled: !saving,
                    maxLength: 30,
                    decoration: const InputDecoration(labelText: '닉네임'),
                  ),
                  TextField(
                    controller: handle,
                    enabled: !saving,
                    maxLength: 20,
                    decoration: const InputDecoration(
                      labelText: '고유 ID',
                      helperText: '영문 소문자·숫자·밑줄 3~20자',
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                const Text('기본 가구로 방을 시작해요.'),
                for (final type in types)
                  ListTile(
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(type['name'] as String),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: saving ? null : submit,
                  child: Text(saving ? '저장 중…' : '완료'),
                ),
              ],
            ),
          ),
  );
}
