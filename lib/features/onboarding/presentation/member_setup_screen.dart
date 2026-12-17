import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/network/member_api.dart';
import '../../../core/widgets/app_notice.dart';
import '../../room/data/room_repository.dart';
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
  bool loading = true, saving = false, needsProfile = true;
  String? error;
  MemberApiSession? _session;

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
      _session = await repo.api.captureSession(isActive: () => mounted);
      final me = await repo.me(session: _session);
      if (!mounted) return;
      setState(() {
        needsProfile = me['profileCompleted'] != true;
        nickname.text = me['nickname'] as String? ?? '';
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
          await AutomaticMemberProfile(_session!).save(nickname.text);
        } else {
          final available = await _session!.request(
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
          await _session!.request(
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
      await repo.create(session: _session);
      await _session?.ensureActive();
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
