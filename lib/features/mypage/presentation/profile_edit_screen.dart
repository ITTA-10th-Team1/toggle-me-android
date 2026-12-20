import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_notice.dart';
import '../../auth/data/nickname_rule.dart';
import '../data/models/my_profile.dart';
import '../data/profile_edit_service.dart';
import 'widgets/my_page_style.dart';
import 'widgets/my_page_top_bar.dart';
import 'widgets/profile_photo.dart';
import 'widgets/profile_photo_sheet.dart';

/// 앨범에서 사진 한 장을 골라 바이트로 돌려줘요. 취소하면 null.
typedef ProfilePhotoPicker = Future<Uint8List?> Function();

/// 프로필 편집: 마이페이지 프로필 카드의 [편집]으로 들어와요.
/// - 사진: 카메라 버튼 → 바텀시트(앨범에서 선택 / 기본 이미지로 변경)
/// - 닉네임: 한글, 영문, 숫자 2~10자
/// - 바뀐 게 있을 때만 [저장]이 켜지고, 저장하면 마이페이지로 돌아가요.
///   돌아갈 때 true를 넘겨서 마이페이지가 새 닉네임·사진을 다시 불러와요.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({
    super.key,
    this.initialProfile,
    this.service,
    this.pickPhoto,
  });

  /// 마이페이지에서 넘겨준 지금 닉네임과 사진. 없으면 서버에서 불러와요.
  final MyProfile? initialProfile;
  final ProfileEditService? service;

  /// 테스트에서 앨범 대신 넣어요. 안 넣으면 기기 앨범을 열어요.
  final ProfilePhotoPicker? pickPhoto;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final ProfileEditService _service =
      widget.service ?? ApiProfileEditService();

  final _nicknameController = TextEditingController();
  final _nicknameFocus = FocusNode();

  /// 서버에 저장돼 있는 닉네임 (바뀌었는지 비교용)
  String? _savedNickname;

  /// 서버에 저장돼 있는 사진 주소. null이면 기본 이미지예요.
  String? _savedPhotoUrl;

  /// 앨범에서 새로 고른 사진 (저장 전). null이면 새로 고르지 않았어요.
  Uint8List? _newPhoto;

  /// [기본 이미지로 변경]을 골랐는지 (저장하면 서버의 사진을 지워요)
  bool _resetPhoto = false;

  String? _loadError;
  bool _saving = false;

  /// 저장에 한 번이라도 성공했는지. 돌아갈 때 마이페이지에 알려줘요.
  bool _savedAny = false;

  @override
  void initState() {
    super.initState();
    _nicknameController.addListener(_refresh);
    _nicknameFocus.addListener(_refresh);
    final initial = widget.initialProfile;
    if (initial != null) {
      _setSavedProfile(initial);
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _nicknameFocus.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _setSavedProfile(MyProfile profile) {
    _savedNickname = profile.nickname;
    _nicknameController.text = profile.nickname;
    _savedPhotoUrl = profile.profileImageUrl;
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final profile = await _service.loadProfile();
      if (!mounted) return;
      setState(() => _setSavedProfile(profile));
    } on ProfileEditException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = const ProfileEditException().message);
      }
    }
  }

  String get _nickname => _nicknameController.text;
  bool get _nicknameValid => NicknameRule.isValid(_nickname);
  bool get _nicknameChanged => _nickname != _savedNickname;
  bool get _photoChanged => _newPhoto != null || _resetPhoto;

  /// 닉네임 규칙은 닉네임을 바꿀 때만 검사해요. (PR #30 리뷰)
  /// 예전 규칙이나 카카오 닉네임으로 가입해 지금 규칙(2~10자)에 안 맞는 계정도
  /// 사진만 바꾸거나 지울 수 있어야 해요. 서버는 닉네임을 30자까지 받아요.
  bool get _nicknameOk => !_nicknameChanged || _nicknameValid;

  bool get _canSave =>
      !_saving && _nicknameOk && (_nicknameChanged || _photoChanged);

  /// 바꾼 닉네임이 규칙에 안 맞고 입력칸을 벗어났으면 안내해요. (입력 중에는 아래 안내 문구만)
  String? get _nicknameError => !_nicknameOk && !_nicknameFocus.hasFocus
      ? '${NicknameRule.guide}로 입력해 주세요.'
      : null;

  // ───────── 동작 ─────────

  /// ←·휴대폰 뒤로가기. 저장 중에는 막아요. (응답이 늦게 와도 화면이 꼬이지 않게)
  void _goBack() {
    if (_saving) {
      showAppNotice(context, '저장하고 있어요. 잠시만 기다려 주세요.');
      return;
    }
    _leave();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop(_savedAny);
    } else {
      context.go(AppRoutes.mypage);
    }
  }

  Future<void> _changePhoto() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final action = await showProfilePhotoSheet(context);
    if (!mounted || action == null) return;

    switch (action) {
      case ProfilePhotoAction.reset:
        setState(() {
          _newPhoto = null;
          // 서버에 사진이 있을 때만 지울 게 있어요. (없으면 바뀐 게 없어요)
          _resetPhoto = _savedPhotoUrl != null;
        });
      case ProfilePhotoAction.album:
        try {
          final bytes = await (widget.pickPhoto ?? _pickFromAlbum)();
          if (mounted && bytes != null) {
            setState(() {
              _newPhoto = bytes;
              _resetPhoto = false;
            });
          }
        } catch (_) {
          if (mounted) showAppNotice(context, '사진을 불러오지 못했어요.');
        }
    }
  }

  static Future<Uint8List?> _pickFromAlbum() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      imageQuality: 85,
    );
    return file?.readAsBytes();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      if (_nicknameChanged) {
        final nickname = _nickname;
        await _service.saveNickname(nickname);
        _savedNickname = nickname;
        _savedAny = true;
      }
      final newPhoto = _newPhoto;
      if (newPhoto != null) {
        _savedPhotoUrl = await _service.savePhoto(newPhoto);
        _newPhoto = null;
        _savedAny = true;
      } else if (_resetPhoto) {
        await _service.deletePhoto();
        _savedPhotoUrl = null;
        _resetPhoto = false;
        _savedAny = true;
      }
      if (!mounted) return;
      showAppNotice(context, '프로필을 저장했어요.');
      _leave();
    } on ProfileEditException catch (e) {
      if (mounted) showAppNotice(context, e.message);
    } catch (_) {
      if (mounted) showAppNotice(context, const ProfileEditException().message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ───────── 화면 ─────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // 뒤로가기는 직접 처리해요. (저장 중 막기, 저장했는지 마이페이지에 알려주기)
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: MyPageStyle.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: MyPageStyle.sidePadding,
            ),
            child: Column(
              children: [
                _TopBar(onBack: _goBack),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final loadError = _loadError;
    if (loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(loadError, style: MyPageStyle.message),
            const SizedBox(height: 12),
            TextButton(onPressed: _load, child: const Text('다시 시도')),
          ],
        ),
      );
    }
    if (_savedNickname == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.roomAccent),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 24, bottom: 24),
            children: [
              Center(
                child: _PhotoButton(
                  bytes: _newPhoto,
                  // 기본 이미지로 바꾸기로 했으면 저장된 사진도 숨겨요.
                  imageUrl: _resetPhoto ? null : _savedPhotoUrl,
                  onPressed: _changePhoto,
                ),
              ),
              const SizedBox(height: 36),
              _NicknameField(
                controller: _nicknameController,
                focusNode: _nicknameFocus,
                errorText: _nicknameError,
                enabled: !_saving,
                onSubmitted: (_) => _save(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _SaveButton(
            saving: _saving,
            onPressed: _canSave ? _save : null,
          ),
        ),
      ],
    );
  }
}

/// 맨 위 줄: 왼쪽 뒤로가기 + 가운데 제목
class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: MyPageCircleButton(
              tooltip: '뒤로가기',
              icon: Icons.arrow_back,
              onPressed: onBack,
            ),
          ),
          const Text(
            '프로필 편집',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 동그란 프로필 사진 + 오른쪽 아래 카메라 버튼
class _PhotoButton extends StatelessWidget {
  const _PhotoButton({
    required this.bytes,
    required this.imageUrl,
    required this.onPressed,
  });

  /// 새로 고른 사진 (저장 전)
  final Uint8List? bytes;

  /// 서버에 저장된 사진 주소
  final String? imageUrl;
  final VoidCallback onPressed;

  static const size = 120.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          ProfilePhoto(
            size: size,
            bytes: bytes,
            imageUrl: imageUrl,
            placeholder: const _DefaultPhoto(),
          ),
          Positioned(
            right: 0,
            bottom: 4,
            child: SizedBox.square(
              dimension: 36,
              child: IconButton(
                tooltip: '프로필 사진 변경',
                onPressed: onPressed,
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.white,
                  shape: const CircleBorder(
                    side: BorderSide(color: MyPageStyle.cardBorder),
                  ),
                ),
                icon: const Icon(
                  Icons.photo_camera_outlined,
                  size: 18,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// TODO(design): 디자이너 기본 프로필 이미지가 나오면 교체
class _DefaultPhoto extends StatelessWidget {
  const _DefaultPhoto();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: MyPageStyle.placeholder,
      child: Icon(Icons.person, size: 64, color: AppColors.white),
    );
  }
}

/// '닉네임' 제목 + 흰 입력칸(오른쪽에 글자 수) + 안내·오류 문구
class _NicknameField extends StatelessWidget {
  const _NicknameField({
    required this.controller,
    required this.focusNode,
    required this.errorText,
    required this.enabled,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? errorText;
  final bool enabled;
  final ValueChanged<String> onSubmitted;

  static const _error = Color(0xFFE5484D);

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );

  @override
  Widget build(BuildContext context) {
    final errorText = this.errorText;
    final hasError = errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 6),
          child: Text(
            '닉네임',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.allow(NicknameRule.allowedChars),
            LengthLimitingTextInputFormatter(NicknameRule.maxLength),
          ],
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            hintText: '닉네임을 입력해 주세요',
            hintStyle: const TextStyle(fontSize: 16, color: AppColors.textHint),
            filled: true,
            fillColor: AppColors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 16,
            ),
            suffixText:
                '${controller.text.characters.length}/${NicknameRule.maxLength}',
            suffixStyle: const TextStyle(
              fontSize: 13,
              color: MyPageStyle.grayText,
            ),
            enabledBorder: _border(hasError ? _error : MyPageStyle.cardBorder),
            disabledBorder: _border(MyPageStyle.cardBorder),
            focusedBorder: _border(hasError ? _error : AppColors.roomAccent),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Text(
            errorText ?? NicknameRule.guide,
            style: TextStyle(
              fontSize: 12,
              color: hasError ? _error : MyPageStyle.grayText,
            ),
          ),
        ),
      ],
    );
  }
}

/// 맨 아래 [저장]: 바뀐 게 없으면 회색, 있으면 주황색. 저장 중에는 빙글빙글
class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.saving, required this.onPressed});

  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed: saving ? () {} : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.roomAccent,
          foregroundColor: AppColors.textPrimary,
          disabledBackgroundColor: AppColors.disabled,
          disabledForegroundColor: AppColors.textHint,
          shape: const StadiumBorder(),
        ),
        child: saving
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.textPrimary,
                ),
              )
            : const Text(
                '저장',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
      ),
    );
  }
}
