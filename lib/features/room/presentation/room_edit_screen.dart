import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/network/member_api.dart';
import '../../guide/presentation/tutorial_coach.dart';
import '../data/room_repository.dart';
import '../domain/room_data.dart';
import 'room_edit_controls.dart';
import '../domain/room_furniture_catalog.dart';
import 'room_model_view.dart';
import 'room_background.dart';

class RoomEditScreen extends StatefulWidget {
  const RoomEditScreen({
    super.key,
    required this.furniture,
    required this.onSave,
    this.showGuide = false,
    this.onGuideComplete,
  });

  final bool showGuide;
  final Future<void> Function()? onGuideComplete;
  final List<RoomFurniture> furniture;
  final Future<void> Function(List<RoomFurniture>) onSave;

  @override
  State<RoomEditScreen> createState() => _RoomEditScreenState();
}

class _RoomEditScreenState extends State<RoomEditScreen> {
  late List<RoomFurniture> _draft = List.of(widget.furniture);
  final _preview = GlobalKey<RoomModelViewState>();
  String? _selected;
  Rect? _selectionBounds;
  final _stageTarget = GlobalKey();
  final _selectionTarget = GlobalKey();
  final _rotateTarget = GlobalKey();
  final _removeTarget = GlobalKey();
  final _restoreTarget = GlobalKey();
  final _saveTarget = GlobalKey();
  late int _guideStep = widget.showGuide ? 1 : 0;

  String? get _example {
    final available = _draft.where(
      (item) =>
          !item.hidden &&
          item.code != 'box' &&
          RoomFurnitureCatalog.forFurniture(item) != null,
    );
    return (available.where((item) => item.code == 'fridge').firstOrNull ??
            available.firstOrNull)
        ?.code;
  }

  CoachStep? get _coach {
    if (_guideStep == 0 || _pendingBoxSave != null) return null;
    final hasSelection = _selectionBounds != null && _selected != null;
    final (target, message, above) = switch (_guideStep) {
      1 => (
        hasSelection ? _selectionTarget : _stageTarget,
        '가구를 눌러서\n원하는 곳으로 옮길 수 있어요',
        false,
      ),
      2 => (
        hasSelection && _selected != 'box' ? _rotateTarget : _stageTarget,
        '가구 옆 ↻를 누르면\n가구 방향을 돌릴 수 있어요',
        false,
      ),
      3 => (_removeTarget, '⊖를 누르면\n가구를 방에서 뺄 수 있어요', true),
      4 => (_restoreTarget, '뺀 가구는 여기에 모여요.\n⊕를 누르면 다시 방에 넣어요', true),
      _ => (_saveTarget, '다 꾸몄으면\n저장을 눌러 방에 반영해요', false),
    };
    return CoachStep(
      _guideStep,
      target,
      message,
      above: above,
      roomEdit: true,
      action: _guideStep < 5 ? '다음' : null,
      onNext: _guideStep < 5 ? _nextGuide : null,
      blockTarget: _guideStep < 5,
    );
  }

  void _nextGuide() {
    if (_guideStep < 1 || _guideStep >= 5) return;
    if (_guideStep == 1 && _example != null) _select(_example!);
    if (_guideStep == 2) _select('');
    setState(() => _guideStep++);
  }

  Future<void> _finishGuide() async {
    if (_guideStep == 0) return;
    setState(() => _guideStep = 0);
    try {
      await widget.onGuideComplete?.call();
    } catch (_) {
      if (mounted) _showNotice('튜토리얼 완료 상태를 저장하지 못했어요.');
    }
  }

  bool get _busy => _saving || _confirming;
  bool _saving = false;
  List<RoomFurniture>? _pendingBoxSave;
  bool get _editingLocked => _busy || _pendingBoxSave != null;
  bool _reloadOnClose = false;
  bool _confirming = false;
  String? _notice;
  Timer? _noticeTimer;

  bool get _visibilityChanged => _draft.indexed.any(
    (entry) => entry.$2.hidden != widget.furniture[entry.$1].hidden,
  );

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }

  void _showNotice(String message) {
    _noticeTimer?.cancel();
    setState(() => _notice = message);
    _noticeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  void _select(String code) {
    if (_editingLocked || _preview.currentState?.ready != true) return;
    final selected = _draft.any((item) => item.code == code && !item.hidden)
        ? code
        : null;
    if (_selected == selected) return;
    setState(() {
      _selected = selected;
      _selectionBounds = null;
      _notice = null;
    });
    _preview.currentState!.edit('select', code: selected);
  }

  void _onReady() {
    if (_guideStep == 1 || _guideStep == 2) {
      final code = _example;
      if (code != null) {
        if (_selected == code) {
          _preview.currentState!.edit('select', code: code);
        } else {
          _select(code);
        }
      }
    }
  }

  void _bounds(String code, Rect bounds) {
    if (_selected == code && bounds != _selectionBounds) {
      setState(() => _selectionBounds = bounds);
    }
  }

  void _toggle(RoomFurniture item) {
    if (_editingLocked) return;
    if (_preview.currentState?.ready != true) {
      _showNotice('방이 로딩된 후 다시 시도해 주세요.');
      return;
    }
    _preview.currentState!.edit(
      'visibility',
      code: item.code,
      visible: item.hidden,
    );
    if (_selected == item.code) _select('');
    setState(() {
      _draft = [
        for (final other in _draft)
          if (other.typeId == item.typeId)
            other.copyWith(hidden: !item.hidden)
          else
            other,
      ];
    });
    if (!item.hidden) {
      final label = RoomFurnitureCatalog.byCode[item.code]!.label;
      _showNotice('$label · 뺀 가구로 옮겼어요.');
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    var draft = _pendingBoxSave;
    if (draft == null && _preview.currentState?.ready != true) {
      if (_guideStep == 5) await _finishGuide();
      return;
    }
    setState(() => _saving = true);
    try {
      if (draft == null) {
        final snapshot = await _preview.currentState!.snapshot(saving: true);
        if (!mounted) return;
        if (snapshot['overlap'] case [String first, String second]) {
          final a = RoomFurnitureCatalog.byCode[first]!.label;
          final b = RoomFurnitureCatalog.byCode[second]!.label;
          _showNotice('가구가 겹쳐 저장할 수 없어요.\n$a · $b 사이를 조금 띄워 주세요.');
          return;
        }
        final poses = snapshot['poses'] as Map;
        if (!_visibilityChanged && poses.isEmpty) {
          await _finishGuide();
          if (mounted) Navigator.of(context).pop(_reloadOnClose);
          return;
        }
        draft = List.unmodifiable(
          _draft.map((item) {
            if (!poses.containsKey(item.code)) return item;
            final pose = RoomPose.parse(poses[item.code]);
            if (pose == null) {
              throw const FormatException('Invalid furniture pose');
            }
            return item.copyWith(pose: pose);
          }),
        );
      }
      await widget.onSave(draft);
      if (mounted) await _finishGuide();
      if (mounted) Navigator.of(context).pop(true);
    } on LocalBoxSaveException catch (error) {
      if (!mounted) return;
      if (error.serverSaved && draft != null) {
        final box = draft.singleWhere((item) => item.isLocalBox);
        _noticeTimer?.cancel();
        setState(() {
          _pendingBoxSave = [box];
          _notice = null;
        });
      } else {
        _showNotice('상자를 기기에 저장하지 못했어요. 다시 눌러 주세요.');
      }
    } on MemberApiException catch (error) {
      if (error.code == 'ROOM_EDIT_OUTDATED') _reloadOnClose = true;
      if (mounted) _showNotice(error.message);
    } catch (_) {
      if (mounted) _showNotice('방 편집을 저장하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _close() async {
    if (_busy) return;
    final pendingBox = _pendingBoxSave != null;
    if (_guideStep != 0 && !pendingBox) {
      await _finishGuide();
      return;
    }
    setState(() => _confirming = true);
    var changed = pendingBox || _visibilityChanged;
    if (!changed && _preview.currentState?.ready == true) {
      try {
        final snapshot = await _preview.currentState!.snapshot(saving: false);
        changed = (snapshot['poses'] as Map).isNotEmpty;
      } catch (_) {
        changed = true;
      }
    }
    if (!mounted) return;
    if (!changed) {
      Navigator.of(context).pop(_reloadOnClose);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (_) => _DiscardRoomEditDialog(pendingBox: pendingBox),
    );
    if (!mounted) return;
    setState(() => _confirming = false);
    if (discard == true) {
      Navigator.of(context).pop(pendingBox || _reloadOnClose);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: TutorialCoach(
          step: _coach,
          onExit: _finishGuide,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                      child: SizedBox(
                        height: 48,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Text(
                              '방 편집',
                              style: AppTextStyles.head2.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: IconButton(
                                tooltip: '방 편집 닫기',
                                onPressed: _saving ? null : _close,
                                style: IconButton.styleFrom(
                                  backgroundColor: AppColors.surfaceMuted,
                                ),
                                icon: const Icon(Icons.close, size: 20),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                key: _saveTarget,
                                onPressed: _saving ? null : _save,
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.roomAccent,
                                ),
                                child: _saving
                                    ? const SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        _pendingBoxSave == null
                                            ? '저장'
                                            : '상자 재저장',
                                        style: AppTextStyles.body1,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                      child: Semantics(
                        liveRegion: _pendingBoxSave != null,
                        child: Text(
                          _pendingBoxSave == null
                              ? '가구를 눌러 옮기거나 돌리고, 아래에서 빼거나 넣을 수 있어요'
                              : '가구 변경은 저장됐어요. 상자 변경을 저장하려면 상자 재저장을 눌러 주세요.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption,
                        ),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final panelHeight = math.min(
                            345.0,
                            constraints.maxHeight * .46,
                          );
                          return Column(
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    AbsorbPointer(
                                      absorbing: _editingLocked,
                                      child: RoomBackground(
                                        editing: true,
                                        child: RoomStage(
                                          editing: true,
                                          child: Stack(
                                            key: _stageTarget,
                                            fit: StackFit.expand,
                                            children: [
                                              RoomModelView(
                                                key: _preview,
                                                editing: true,
                                                onFurniture: _select,
                                                onSelectionBounds: _bounds,
                                                onReady: _onReady,
                                                furniture: _draft,
                                              ),
                                              if ((_selected, _selectionBounds)
                                                  case (
                                                    final String code,
                                                    final Rect bounds,
                                                  ))
                                                RoomEditControls(
                                                  key: ValueKey(code),
                                                  bounds: bounds,
                                                  outlineKey: _selectionTarget,
                                                  rotateKey: _rotateTarget,
                                                  label: RoomFurnitureCatalog
                                                      .byCode[code]!
                                                      .label,
                                                  fixed: code == 'box',
                                                  onCommand: (action, delta) =>
                                                      _preview.currentState
                                                          ?.edit(
                                                            action,
                                                            code: code,
                                                            delta: delta,
                                                          ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_notice case final String notice)
                                      Positioned(
                                        left: 12,
                                        right: 12,
                                        bottom: 14,
                                        child: Center(
                                          child: _RoomEditNotice(notice),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                height: panelHeight,
                                child: DecoratedBox(
                                  decoration: const BoxDecoration(
                                    color: AppColors.white,
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(18),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(
                                          top: 9,
                                          bottom: 10,
                                        ),
                                        child: _SheetHandle(),
                                      ),
                                      Expanded(
                                        child: _FurniturePanel(
                                          furniture: _draft,
                                          removeTarget: _removeTarget,
                                          restoreTarget: _restoreTarget,
                                          selected: _selected,
                                          onSelect: _editingLocked
                                              ? null
                                              : _select,
                                          onToggle: _editingLocked
                                              ? null
                                              : _toggle,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Container(
    height: 5,
    width: 42,
    decoration: BoxDecoration(
      color: AppColors.border,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}

class _FurniturePanel extends StatelessWidget {
  const _FurniturePanel({
    required this.furniture,
    required this.onToggle,
    required this.selected,
    required this.onSelect,
    required this.removeTarget,
    required this.restoreTarget,
  });

  final List<RoomFurniture> furniture;
  final String? selected;
  final ValueChanged<String>? onSelect;
  final GlobalKey removeTarget, restoreTarget;
  final ValueChanged<RoomFurniture>? onToggle;
  @override
  Widget build(BuildContext context) {
    final supported = [
      for (final item in furniture)
        if (RoomFurnitureCatalog.forFurniture(item)
            case final RoomFurnitureCatalog catalog)
          (item, catalog),
    ];
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('가구 배치', style: AppTextStyles.head3),
              Text(
                '${supported.where((pair) => !pair.$1.hidden).length}개 배치 중',
                style: AppTextStyles.caption,
              ),
            ],
          ),
          for (final hidden in [false, true]) ...[
            const SizedBox(height: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hidden ? '뺀 가구' : '방에 있는 가구', style: AppTextStyles.body2),
                const SizedBox(height: 8),
                if (supported.every((pair) => pair.$1.hidden != hidden))
                  Text(
                    hidden ? '모든 가구가 방에 있어요' : '방에 있는 가구가 없어요',
                    key: hidden ? restoreTarget : removeTarget,
                    style: AppTextStyles.caption,
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(0, 6, 6, 4),
                    child: Row(
                      spacing: 12,
                      children: [
                        for (final (index, (item, catalog))
                            in supported
                                .where((row) => row.$1.hidden == hidden)
                                .indexed)
                          _FurnitureTile(
                            key: index == 0
                                ? (hidden ? restoreTarget : removeTarget)
                                : null,
                            catalog: catalog,
                            fixed: item.code == 'box',
                            selected: selected == item.code,
                            onSelect: hidden || onSelect == null
                                ? null
                                : () => onSelect!(item.code),
                            hidden: hidden,
                            onToggle: onToggle == null
                                ? null
                                : () => onToggle!(item),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FurnitureTile extends StatelessWidget {
  const _FurnitureTile({
    super.key,
    required this.catalog,
    required this.selected,
    required this.onSelect,
    required this.hidden,
    required this.fixed,
    this.onToggle,
  });
  final RoomFurnitureCatalog catalog;
  final bool selected;
  final VoidCallback? onSelect;
  final bool hidden, fixed;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Semantics(
                label: '${catalog.label} 선택',
                button: onSelect != null,
                selected: selected,
                child: InkWell(
                  onTap: onSelect,
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    width: 72,
                    height: 72,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.background : null,
                      border: Border.all(
                        color: selected
                            ? AppColors.roomAccent
                            : AppColors.surfaceMuted,
                        width: selected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: _FurnitureImage(catalog.asset),
                  ),
                ),
              ),
              if (fixed)
                const Positioned(
                  left: 6,
                  top: 6,
                  child: Icon(
                    Icons.lock_outline,
                    size: 12,
                    semanticLabel: '위치 고정',
                  ),
                ),
              Positioned(
                top: -10,
                right: -10,
                child: IconButton(
                  tooltip: hidden
                      ? '${catalog.label} 추가'
                      : '${catalog.label} 빼기',
                  onPressed: onToggle,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(37, 37),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hidden ? AppColors.roomAccent : AppColors.black,
                    ),
                    child: Icon(
                      hidden ? Icons.add : Icons.remove,
                      color: AppColors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            catalog.label,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}

class _FurnitureImage extends StatelessWidget {
  const _FurnitureImage(this.asset);
  final String asset;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/room/raster/$asset',
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

class _RoomEditNotice extends StatelessWidget {
  const _RoomEditNotice(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.roomOffOverlay,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.info_outline, size: 16, color: AppColors.white),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                message,
                style: AppTextStyles.caption.copyWith(color: AppColors.white),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DiscardRoomEditDialog extends StatelessWidget {
  const _DiscardRoomEditDialog({required this.pendingBox});

  final bool pendingBox;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AppColors.white,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 312),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 34, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              pendingBox ? '상자 변경을 버릴까요?' : '방 편집을 그만둘까요?',
              textAlign: TextAlign.center,
              style: AppTextStyles.head2.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              pendingBox ? '저장된 가구 변경은 방에 반영돼요.' : '저장되지 않은 변경사항은 사라져요',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 24),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      backgroundColor: AppColors.buttonSecondary,
                      side: const BorderSide(color: AppColors.border),
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    child: const Text('계속 편집'),
                  ),
                ),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: FilledButton.styleFrom(
                      foregroundColor: AppColors.black,
                      backgroundColor: AppColors.roomAccent,
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    child: const Text('그만두기'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
