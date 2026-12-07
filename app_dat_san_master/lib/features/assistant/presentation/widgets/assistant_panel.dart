import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/services/location_service.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../../community/data/community_api.dart';
import '../../../community/presentation/community_game_detail_screen.dart';
import '../../data/models/assistant_models.dart';
import '../../data/voice_media.dart';
import '../providers/assistant_provider.dart';
import 'booking_payment_card.dart';
import 'booking_proposal_card.dart';
import 'chat_bubble.dart';

/// Khung chat Trợ lý AI đặt sân (tương thích cả Mobile bottom-sheet và Chrome Desktop floating card).
class AssistantPanel extends StatefulWidget {
  const AssistantPanel({super.key, this.voiceMedia, this.locationService});

  final VoiceMedia? voiceMedia;
  final LocationService? locationService;

  static Future<void> open(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 660),
    backgroundColor: Colors.transparent,
    builder: (_) => const AssistantPanel(),
  );

  @override
  State<AssistantPanel> createState() => _AssistantPanelState();
}

class _AssistantPanelState extends State<AssistantPanel>
    with WidgetsBindingObserver {
  final TextEditingController _input = TextEditingController();
  final FocusNode _draftFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  late final VoiceMedia _media = widget.voiceMedia ?? VoiceMedia();
  Timer? _recordingLimit;
  BookingProposal? _recordingFor;
  bool _recording = false;
  bool _voiceBusy = false;
  bool _voiceUsed = false;
  bool _foreground = true;
  bool _locating = false;
  LocationResult? _location;
  String? _locationMessage;
  bool _canPickManualArea = false;

  static const _hanoiAreas = <({String label, double lat, double lng})>[
    (label: 'Cầu Giấy', lat: 21.0362, lng: 105.7906),
    (label: 'Nam Từ Liêm', lat: 21.0191, lng: 105.7634),
    (label: 'Thanh Xuân', lat: 20.9949, lng: 105.8130),
    (label: 'Đống Đa', lat: 21.0181, lng: 105.8292),
    (label: 'Ba Đình', lat: 21.0338, lng: 105.8142),
    (label: 'Hoàn Kiếm', lat: 21.0285, lng: 105.8542),
    (label: 'Tây Hồ', lat: 21.0694, lng: 105.8236),
    (label: 'Hai Bà Trưng', lat: 21.0067, lng: 105.8573),
    (label: 'Hà Đông', lat: 20.9712, lng: 105.7788),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) return;
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      unawaited(_cancelRecording());
      unawaited(_media.stopPlayback().catchError((_) {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingLimit?.cancel();
    unawaited(_media.dispose().catchError((_) {}));
    _input.dispose();
    _draftFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    unawaited(_media.stopPlayback().catchError((_) {}));
    _scrollToBottom();
    final provider = context.read<AssistantProvider>();
    await provider.send(text, location: _location);
    if (!mounted) return;
    final reply = provider.turns.last;
    if (reply.proposal != null ||
        reply.communityGames.isNotEmpty ||
        reply.payment != null) {
      _draftFocus.unfocus();
    }
    _scrollToBottom();
  }

  void _notice(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleLocation({bool search = false}) async {
    if (_locating) return;
    if (_location != null && !search) {
      setState(() => _location = null);
      return;
    }
    final provider = context.read<AssistantProvider>();
    setState(() {
      _locating = true;
      _locationMessage = null;
      _canPickManualArea = false;
    });
    final result = await (widget.locationService ?? LocationService.instance)
        .layViTri(dungCache: false);
    if (!mounted) return;
    setState(() {
      _locating = false;
      _location = result.ok ? result : null;
      _locationMessage = result.ok ? null : result.thongDiep;
      _canPickManualArea = !result.ok &&
          (result.failure == LocationFailure.unavailable ||
              result.failure == LocationFailure.timeout);
    });
    if (search && result.ok) {
      await provider.send('Tìm sân gần tôi', location: result);
      _scrollToBottom();
    }
  }

  Future<void> _pickManualArea() async {
    final picked = await showModalBottomSheet<({String label, double lat, double lng})>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn khu vực hiện tại của bạn',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final area in _hanoiAreas)
                    ActionChip(
                      label: Text(area.label),
                      onPressed: () => Navigator.of(ctx).pop(area),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || picked == null) return;
    (widget.locationService ?? LocationService.instance)
        .datViTriThuCong(picked.lat, picked.lng);
    setState(() {
      _location = LocationResult.success(picked.lat, picked.lng);
      _locationMessage = 'Đang dùng khu vực: ${picked.label}';
      _canPickManualArea = false;
    });
  }

  Future<void> _startRecording([BookingProposal? proposal]) async {
    final provider = context.read<AssistantProvider>();
    if (!_foreground ||
        _voiceBusy ||
        _locating ||
        _recording ||
        provider.isSending ||
        provider.hasConfirmationInProgress) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _voiceBusy = true);
    try {
      final started = await _media.start();
      if (!mounted) return;
      if (!_foreground && started) {
        await _media.cancel();
        return;
      }
      if (!started) {
        _notice('Bạn cần cấp quyền micro để ghi âm.');
        return;
      }
      setState(() {
        _recording = true;
        _recordingFor = proposal;
        _voiceUsed = true;
      });
      _recordingLimit = Timer(VoiceMedia.maxRecording, _finishRecording);
    } catch (e) {
      debugPrint('[AssistantPanel] Loi mo micro: $e');
      if (mounted) {
        final msg = e.toString().toLowerCase().contains('notallowed') ||
                e.toString().toLowerCase().contains('permission')
            ? 'Trình duyệt đang chặn quyền micro. Hãy bấm biểu tượng ổ khóa trên thanh địa chỉ để cho phép.'
            : 'Không mở được micro trên thiết bị này. Bạn có thể nhập chữ hoặc thử lại.';
        _notice(msg);
      }
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  Future<void> _finishRecording() async {
    if (!_recording || _voiceBusy) return;
    final provider = context.read<AssistantProvider>();
    final proposal = _recordingFor;
    _endRecording();
    try {
      final wav = await _media.finish();
      if (!mounted) return;
      if (wav == null) {
        _notice('Chưa có bản ghi phù hợp. Bạn hãy thử ghi lại.');
        return;
      }
      final voice = await provider.sendVoice(
        wav,
        proposal: proposal,
        location: _location,
        panelIsActive: () =>
            mounted &&
            _foreground &&
            ModalRoute.of(context)?.isCurrent == true,
      );
      if (!mounted) return;
      _scrollToBottom();
      final answer = voice?.wav;
      if (answer != null && _foreground) {
        await _media.play(answer);
      } else if (voice?.audioUnavailable ?? false) {
        _notice('Câu trả lời chữ đã sẵn sàng. Chưa phát được giọng nói.');
      }
    } catch (_) {
      if (mounted) {
        _notice(
          'Không đọc hoặc phát được âm thanh. Bạn có thể nhập chữ hoặc thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  Future<void> _cancelRecording() async {
    if (!_recording || _voiceBusy) return;
    _endRecording();
    try {
      await _media.cancel();
    } catch (_) {
      if (mounted) {
        _notice('Không kết thúc được bản ghi. Bạn hãy mở lại khung chat.');
      }
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  void _endRecording() {
    _recordingLimit?.cancel();
    setState(() {
      _recording = false;
      _recordingFor = null;
      _voiceBusy = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssistantProvider>();
    final starting = provider.turns.length <= 1;
    final canSend = !provider.isSending &&
        !provider.hasConfirmationInProgress &&
        !_voiceBusy &&
        !_locating &&
        !_recording;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isDesktop = AppBreakpoints.isDesktop(context);

    return Padding(
      padding: EdgeInsets.only(
        bottom: bottomInset + (isDesktop ? 16 : 0),
        left: isDesktop ? 16 : 0,
        right: isDesktop ? 16 : 0,
      ),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: FractionallySizedBox(
          heightFactor: isDesktop ? .86 : .92,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: isDesktop
                  ? BorderRadius.circular(24)
                  : const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: AppColors.elevatedShadow,
            ),
            child: Column(
              children: [
                _Header(
                  onClear: canSend && !starting
                      ? () {
                          setState(() {
                            _location = null;
                            _locationMessage = null;
                          });
                          provider.clear();
                          unawaited(_media.stopPlayback().catchError((_) {}));
                        }
                      : null,
                ),
                Expanded(
                  child: starting
                      ? _AssistantPrompts(
                          onPick: canSend ? _prefill : null,
                          onNearby: canSend
                              ? () => _toggleLocation(search: true)
                              : null,
                        )
                      : ListView.builder(
                          controller: _scroll,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          itemCount: provider.turns.length,
                          itemBuilder: (_, index) {
                            final turn = provider.turns[index];
                            final payment = turn.payment;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ChatBubble(turn: turn),
                                if (turn.proposal != null)
                                  BookingProposalCard(
                                    proposal: turn.proposal!,
                                    enabled: canSend,
                                    onVoiceConfirm: () =>
                                        _startRecording(turn.proposal),
                                  ),
                                for (final game in turn.communityGames)
                                  _GameCard(game: game),
                                if (payment != null)
                                  BookingPaymentCard(
                                    key: ValueKey(payment.bookingId),
                                    bookingId: payment.bookingId,
                                    payment: payment,
                                  ),
                                if (turn.paymentChoices.length == 1)
                                  BookingPaymentCard(
                                    key: ValueKey(
                                      turn.paymentChoices.single.bookingId,
                                    ),
                                    bookingId:
                                        turn.paymentChoices.single.bookingId,
                                    bookingDate:
                                        turn.paymentChoices.single.bookingDate,
                                  ),
                                if (turn.paymentChoices.length > 1)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 6,
                                      bottom: 6,
                                    ),
                                    child: SurfaceCard(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      child: ExpansionTile(
                                        title: const Text(
                                          'Thanh toán từng buổi',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        leading: const Icon(
                                          Icons.receipt_long_outlined,
                                          color: AppColors.primaryDark,
                                        ),
                                        children: [
                                          for (final choice
                                              in turn.paymentChoices)
                                            BookingPaymentCard(
                                              key: ValueKey(choice.bookingId),
                                              bookingId: choice.bookingId,
                                              bookingDate: choice.bookingDate,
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
                _Composer(
                  controller: _input,
                  focusNode: _draftFocus,
                  enabled: canSend,
                  recording: _recording,
                  onMic: _recording
                      ? _finishRecording
                      : (canSend ? _startRecording : null),
                  onCancelRecording: _cancelRecording,
                  showVoiceDisclosure: _voiceUsed,
                  confirmationRecording: _recordingFor != null,
                  onSend: _send,
                  locating: _locating,
                  locationOn: _location != null,
                  locationMessage: _locationMessage,
                  onLocation: canSend ? _toggleLocation : null,
                  onPickArea: _canPickManualArea ? _pickManualArea : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _prefill(String draft) {
    _input.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
    _draftFocus.requestFocus();
  }
}

class _AssistantPrompts extends StatelessWidget {
  const _AssistantPrompts({this.onPick, this.onNearby});

  final ValueChanged<String>? onPick;
  final VoidCallback? onNearby;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryLight),
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                size: 32,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Bạn muốn chơi lúc nào?',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Tìm sân, xem giờ trống, dự báo thời tiết hoặc chọn một kèo cùng chơi.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(
                    Icons.my_location_rounded,
                    size: 17,
                    color: AppColors.primaryDark,
                  ),
                  label: const Text('Sân gần tôi'),
                  onPressed: onNearby,
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.schedule_rounded,
                    size: 17,
                    color: AppColors.primaryDark,
                  ),
                  label: const Text('Giờ trống'),
                  onPressed: onPick == null
                      ? null
                      : () => onPick!(
                            'Tìm khung trống 90 phút tối mai tại sân ',
                          ),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.restaurant_outlined,
                    size: 17,
                    color: AppColors.primaryDark,
                  ),
                  label: const Text('Dịch vụ sân'),
                  onPressed: onPick == null
                      ? null
                      : () => onPick!('Cho tôi xem dịch vụ đi kèm tại sân '),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.receipt_long_outlined,
                    size: 17,
                    color: AppColors.primaryDark,
                  ),
                  label: const Text('Hỏi giá sân'),
                  onPressed: onPick == null
                      ? null
                      : () => onPick!('Cho tôi xem bảng giá sân '),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.groups_outlined,
                    size: 17,
                    color: AppColors.primaryDark,
                  ),
                  label: const Text('Kèo Xé vé'),
                  onPressed: onPick == null
                      ? null
                      : () => onPick!('Tìm kèo Xé vé còn chỗ'),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.event_available_outlined,
                    size: 17,
                    color: AppColors.primaryDark,
                  ),
                  label: const Text('Đặt sân'),
                  onPressed: onPick == null
                      ? null
                      : () => onPick!('Tôi muốn đặt sân '),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClear});

  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDeep, AppColors.primary],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 32,
            height: 3.5,
            decoration: BoxDecoration(
              color: Colors.white38,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 19,
                  color: AppColors.pickleLime,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Trợ lý đặt sân',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17.5,
                      ),
                    ),
                    Text(
                      'Hỗ trợ tìm sân, thời tiết & đặt lịch nhanh',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  tooltip: 'Xoá hội thoại',
                  onPressed: onClear,
                  icon: const Icon(Icons.delete_outline, color: Colors.white),
                ),
              IconButton(
                tooltip: 'Đóng',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.recording,
    required this.confirmationRecording,
    required this.showVoiceDisclosure,
    required this.onMic,
    required this.onCancelRecording,
    required this.onSend,
    required this.locating,
    required this.locationOn,
    required this.locationMessage,
    required this.onLocation,
    this.onPickArea,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final bool recording;
  final bool confirmationRecording;
  final bool showVoiceDisclosure;
  final VoidCallback? onMic;
  final VoidCallback onCancelRecording;
  final VoidCallback onSend;
  final bool locating, locationOn;
  final String? locationMessage;
  final VoidCallback? onLocation;
  final VoidCallback? onPickArea;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 10, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!recording)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: FilterChip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      locationOn
                          ? Icons.my_location_rounded
                          : Icons.location_searching_rounded,
                      size: 15,
                    ),
                    label: Text(
                      locating
                          ? 'Đang lấy vị trí…'
                          : locationOn
                              ? 'Chia sẻ vị trí trong chat này'
                              : 'Dùng vị trí',
                    ),
                    selected: locationOn,
                    onSelected:
                        onLocation == null ? null : (_) => onLocation!(),
                  ),
                ),
              ),
            if (!recording && locationMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      locationMessage!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (onPickArea != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: onPickArea,
                        icon: const Icon(Icons.place_outlined, size: 15),
                        label: const Text('Chọn khu vực'),
                      ),
                  ],
                ),
              ),
            if (recording)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.errorSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.graphic_eq_rounded,
                      size: 18,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        confirmationRecording
                            ? 'Nói “xác nhận đặt sân” hoặc “không đặt sân”.'
                            : 'Đang ghi âm · Bấm nút dừng để gửi',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Hủy ghi âm',
                      onPressed: onCancelRecording,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton.filledTonal(
                  tooltip: recording ? 'Dừng và gửi bản ghi' : 'Ghi âm',
                  style: IconButton.styleFrom(
                    backgroundColor:
                        recording ? AppColors.errorSoft : AppColors.primarySoft,
                    foregroundColor:
                        recording ? AppColors.error : AppColors.primaryDark,
                  ),
                  onPressed: onMic,
                  icon: Icon(
                    recording ? Icons.stop_circle : Icons.mic_none_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    enabled: enabled,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    decoration: InputDecoration(
                      hintText: recording
                          ? 'Đang nghe…'
                          : enabled
                              ? 'Nhập câu hỏi…'
                              : 'Đang xử lý…',
                      filled: true,
                      fillColor:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: const BorderSide(
                          color: AppColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  tooltip: 'Gửi tin nhắn',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  onPressed: enabled ? onSend : null,
                  icon: const Icon(Icons.send_rounded, size: 20),
                ),
              ],
            ),
            if (showVoiceDisclosure)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Giọng trả lời do AI tạo',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game});

  final CommunityGamePreview game;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(game.date);
    final day = date == null ? game.date : '${date.day}/${date.month}';
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: EdgeInsets.only(
        left: screenWidth < 360 ? 12 : 36,
        top: 6,
        bottom: 4,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 475),
        child: SurfaceCard(
          padding: const EdgeInsets.all(12),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CommunityGameDetailScreen(
                gameId: game.id,
                api: CommunityApi(),
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.sports_tennis_rounded,
                  size: 19,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      game.courtName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$day · ${game.start}–${game.end}'
                      '${game.address.isEmpty ? '' : ' · ${game.address}'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: 'Còn ${game.seatsLeft} chỗ',
                tone: StatusTone.brand,
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
