import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/sse_client.dart';
import '../../../../shared/widgets/app_state_view.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../../court/data/court_price_repository.dart';
import '../../../court/data/models/price_range.dart';
import '../../data/booked_slot_repository.dart';
import '../../data/models/recurring_booking.dart';
import '../../data/slot_hold_repository.dart';
import '../providers/selected_slot_provider.dart';
import '../widgets/slot_suggestions_sheet.dart';
import 'booking_info_screen.dart';
import 'recurring_booking_screen.dart';

class SlotPickerScreen extends StatefulWidget {
  const SlotPickerScreen({
    super.key,
    required this.id,
    required this.nameSan,
    required this.diaChi,
    this.preferredField,
    this.apiClient,
  });

  final int id;
  final String nameSan;
  final String diaChi;
  final String? preferredField;
  final ApiClient? apiClient;

  @override
  State<SlotPickerScreen> createState() => _SlotPickerScreenState();
}

class _SlotPickerScreenState extends State<SlotPickerScreen> {
  static const _slotCount = 37;
  static final _boundaries = List.generate(
    _slotCount + 1,
    (index) => DateTime.utc(2000, 1, 1, 5, 30 * index),
  );
  static final _times = _boundaries.map(DateFormat('HH:mm').format).toList();
  static final _timePattern = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');

  final _selection = SelectedSlotProvider();
  late final _priceRepository = CourtPriceRepository(
    apiClient: widget.apiClient,
  );
  late final _bookedRepository = BookedSlotRepository(
    apiClient: widget.apiClient,
  );
  late final _holdRepository = SlotHoldRepository(
    apiClient: widget.apiClient,
  );
  late final String _clientId = const Uuid().v4();

  late DateTime _selectedDate = DateUtils.dateOnly(_courtTime);
  List<String> _courts = [];
  Map<String, List<int?>> _prices = {};
  Set<Offset> _booked = {};
  Set<Offset> _otherSelecting = {};
  Map<Offset, DateTime?> _otherLocked = {};
  bool _loading = true;
  bool _locking = false;
  bool _inCheckout = false;
  String? _error;
  SseSubscription? _realtimeSub;
  bool _sseConnected = false;
  Timer? _fallbackTimer;
  Timer? _presenceHeartbeat;

  bool get _realtimeEnabled => widget.apiClient == null && widget.id > 0;
  String get _selectedDateKey => DateFormat('yyyy-MM-dd').format(_selectedDate);

  DateTime get _courtTime =>
      DateTime.now().toUtc().add(const Duration(hours: 7));

  @override
  void initState() {
    super.initState();
    _loadSchedule();
    if (widget.apiClient == null) {
      _realtimeSub = SseClient.connect(
        path: ApiEndpoints.realtimeClubSchedule(widget.id),
        onEvent: _onRealtimeSlotEvent,
        onConnectionChanged: (connected) {
          if (!mounted) return;
          final wasDisconnected = !_sseConnected && connected;
          _sseConnected = connected;
          _syncFallbackTimer();
          if (wasDisconnected && !_loading) {
            unawaited(_refreshBookedSlotsSilently());
          }
        },
      );
      _syncFallbackTimer();
    }
  }

  void _syncFallbackTimer() {
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    if (widget.apiClient != null || _sseConnected) return;
    _fallbackTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && !_loading) {
        unawaited(_refreshBookedSlotsSilently());
      }
    });
  }

  @override
  void dispose() {
    _presenceHeartbeat?.cancel();
    _fallbackTimer?.cancel();
    _realtimeSub?.cancel();
    if (_realtimeEnabled) {
      unawaited(
        _holdRepository.releaseHolds(
          clubId: widget.id,
          bookingDate: _selectedDateKey,
          clientId: _clientId,
          includeLocked: true,
        ),
      );
    }
    _selection.dispose();
    super.dispose();
  }

  void _onRealtimeSlotEvent(SseEvent event) {
    if (!mounted) return;
    if (event.event == 'slot_update') {
      final payload = event.jsonData;
      final eventDate = payload?['bookingDate']?.toString();
      if (eventDate == null ||
          eventDate.isEmpty ||
          eventDate == _selectedDateKey) {
        unawaited(_refreshBookedSlotsSilently());
      }
      return;
    }
    if (event.event == 'slot_presence') {
      final payload = event.jsonData;
      final eventDate = payload?['bookingDate']?.toString();
      if (eventDate != null &&
          eventDate.isNotEmpty &&
          eventDate != _selectedDateKey) {
        return;
      }
      final holds = SlotHoldRepository.parseHoldsList(payload?['holds']);
      _applyHoldEntries(holds);
    }
  }

  void _applyHoldEntries(List<SlotHoldEntry> holds) {
    if (!mounted) return;
    final nextSelecting = <Offset>{};
    final nextLocked = <Offset, DateTime?>{};

    for (final hold in holds) {
      if (hold.clientId == _clientId) continue;
      final row = _courts.indexWhere(
        (c) => c.trim().toUpperCase() == hold.fieldId.trim().toUpperCase(),
      );
      if (row < 0) continue;
      final col = _times.indexOf(hold.timeStart);
      if (col < 0 || col >= _slotCount) continue;
      final cell = Offset(row.toDouble(), col.toDouble());
      if (hold.isLocked) {
        nextLocked[cell] = hold.expiresAt;
      } else if (hold.isSelecting) {
        nextSelecting.add(cell);
      }
    }

    final conflicted = _selection.selectedSlots
        .where((s) => nextLocked.containsKey(s) || nextSelecting.contains(s))
        .toList();
    if (conflicted.isNotEmpty) {
      for (final cell in conflicted) {
        _selection.toggleSlot(cell.dx.toInt(), cell.dy.toInt());
      }
      _syncPresenceHeartbeat();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Một số khung giờ bạn chọn vừa có người khác giữ.'),
        ),
      );
    }

    setState(() {
      _otherSelecting = nextSelecting;
      _otherLocked = nextLocked;
    });
  }

  List<Map<String, String>> _selectedSlotPayload() => _selection.selectedSlots
      .map(
        (s) => {
          'fieldId': _courts[s.dx.toInt()],
          'timeStart': _times[s.dy.toInt()],
        },
      )
      .toList();

  Future<void> _syncSelectionPresence() async {
    if (!_realtimeEnabled || !mounted || _inCheckout || _courts.isEmpty) {
      return;
    }
    try {
      final res = await _holdRepository.updateSelection(
        clubId: widget.id,
        bookingDate: _selectedDateKey,
        clientId: _clientId,
        slots: _selectedSlotPayload(),
      );
      if (!mounted) return;
      if (res.conflicts.isNotEmpty) {
        for (final conflict in res.conflicts) {
          final f = (conflict['fieldId'] ?? '').trim().toUpperCase();
          final t = conflict['timeStart'] ?? '';
          final row = _courts.indexWhere(
            (c) => c.trim().toUpperCase() == f,
          );
          final col = _times.indexOf(t);
          if (row >= 0 && col >= 0 && _selection.isSelected(row, col)) {
            _selection.toggleSlot(row, col);
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Khung giờ vừa có người khác chọn hoặc tạm khóa.'),
          ),
        );
      }
      _applyHoldEntries(res.holds);
    } catch (_) {
      // Bỏ qua lỗi mạng tạm thời khi đồng bộ presence.
    }
  }

  void _syncPresenceHeartbeat() {
    _presenceHeartbeat?.cancel();
    _presenceHeartbeat = null;
    if (!_realtimeEnabled || _selection.selectedSlots.isEmpty || _inCheckout) {
      return;
    }
    _presenceHeartbeat = Timer.periodic(const Duration(seconds: 25), (_) {
      if (mounted && _selection.selectedSlots.isNotEmpty && !_inCheckout) {
        unawaited(_syncSelectionPresence());
      }
    });
  }

  void _toggleSlot(int row, int col) {
    final slot = Offset(row.toDouble(), col.toDouble());
    if (_otherLocked.containsKey(slot)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Khung giờ này đang được người khác tạm khóa 10 phút.'),
        ),
      );
      return;
    }
    if (_otherSelecting.contains(slot)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Khung giờ này đang có người khác chọn.'),
        ),
      );
      return;
    }
    _selection.toggleSlot(row, col);
    if (_realtimeEnabled) {
      _syncPresenceHeartbeat();
      unawaited(_syncSelectionPresence());
    }
  }

  Future<void> _refreshBookedSlotsSilently() async {
    final date = DateFormat('yyyy-MM-dd').format(_selectedDate);
    try {
      final bookedRows = await _bookedRepository.fetchBookedSlots(widget.id);
      if (!mounted) return;
      final booked = <Offset>{};
      for (final item in bookedRows) {
        if (item['booking_date'] != date) continue;
        final field = item['field_id'];
        if (field is! String) continue;
        final row = _courts.indexOf(field);
        if (row < 0) continue;
        final start = DateTime.parse("2000-01-01T${item['time_start']}Z");
        final end = DateTime.parse("2000-01-01T${item['time_end']}Z");
        for (var col = 0; col < _slotCount; col++) {
          if (_boundaries[col].isBefore(end) &&
              _boundaries[col + 1].isAfter(start)) {
            booked.add(Offset(row.toDouble(), col.toDouble()));
          }
        }
      }
      final conflicted =
          _selection.selectedSlots.where(booked.contains).toList();
      if (conflicted.isNotEmpty) {
        for (final cell in conflicted) {
          _selection.toggleSlot(cell.dx.toInt(), cell.dy.toInt());
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Một số khung giờ bạn chọn vừa có người đặt.'),
          ),
        );
      }
      setState(() => _booked = booked);
      if (_realtimeEnabled) {
        final holds = await _holdRepository.fetchHolds(widget.id, date);
        if (mounted) _applyHoldEntries(holds);
      }
    } catch (_) {
      // Bỏ qua lỗi mạng nền khi làm mới real-time.
    }
  }

  Future<void> _loadSchedule() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final date = DateFormat('yyyy-MM-dd').format(_selectedDate);
    try {
      final [priceRows, bookedRows] = await Future.wait<List<dynamic>>([
        _priceRepository.fetchPrices(widget.id),
        _bookedRepository.fetchBookedSlots(widget.id),
      ]);
      if (!mounted) return;

      final prices = _slotPrices(priceRows);
      final courts = prices.keys.toList();
      final preferred = widget.preferredField;
      if (preferred != null && courts.remove(preferred)) {
        courts.insert(0, preferred);
      }

      final booked = <Offset>{};
      for (final item in bookedRows) {
        if (item['booking_date'] != date) continue;
        final field = item['field_id'];
        if (field is! String) continue;
        final row = courts.indexOf(field);
        if (row < 0) continue;
        final start = DateTime.parse("2000-01-01T${item['time_start']}Z");
        final end = DateTime.parse("2000-01-01T${item['time_end']}Z");
        for (var col = 0; col < _slotCount; col++) {
          if (_boundaries[col].isBefore(end) &&
              _boundaries[col + 1].isAfter(start)) {
            booked.add(Offset(row.toDouble(), col.toDouble()));
          }
        }
      }
      setState(() {
        _courts = courts;
        _prices = prices;
        _booked = booked;
        _loading = false;
      });
      if (_realtimeEnabled) {
        try {
          final holds = await _holdRepository.fetchHolds(widget.id, date);
          if (mounted) _applyHoldEntries(holds);
        } catch (_) {}
      }
    } on ApiException catch (error) {
      _showLoadError(error.message);
    } catch (_) {
      _showLoadError('Không tải được giá và lịch sân.');
    }
  }

  Map<String, List<int?>> _slotPrices(List<dynamic> data) {
    final result = <String, List<int?>>{};
    for (final item in data) {
      if (item is! Map<String, dynamic> || item['price'] is! num) continue;
      final band = PriceRange.fromJson(item);
      final bounds =
          band.timeRange.split('-').map((limit) => limit.trim()).toList();
      if (band.nameField.trim().isEmpty ||
          bounds.length != 2 ||
          !bounds.every(_timePattern.hasMatch)) {
        continue;
      }
      for (var col = 0; col < _slotCount; col++) {
        final time = _times[col];
        if (time.compareTo(bounds.first) >= 0 &&
            time.compareTo(bounds.last) < 0) {
          final slots = result.putIfAbsent(
            band.nameField,
            () => List.filled(_slotCount, null),
          );
          slots[col] ??= band.price;
        }
      }
    }
    return result;
  }

  void _showLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
    });
  }

  Future<void> _selectDate() async {
    final today = DateUtils.dateOnly(_courtTime);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(today) ? today : _selectedDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (!mounted || picked == null || picked == _selectedDate) return;
    if (_realtimeEnabled) {
      _presenceHeartbeat?.cancel();
      unawaited(
        _holdRepository.releaseHolds(
          clubId: widget.id,
          bookingDate: _selectedDateKey,
          clientId: _clientId,
          includeLocked: false,
        ),
      );
      _otherSelecting.clear();
      _otherLocked.clear();
    }
    _selectedDate = picked;
    _selection.clearSlots();
    await _loadSchedule();
  }

  bool _isPast(int column, DateTime now) {
    final time = _boundaries[column];
    final start = DateTime.utc(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      time.hour,
      time.minute,
    );
    return !start.isAfter(now);
  }

  int? _price(Offset slot) =>
      _prices[_courts[slot.dx.toInt()]]![slot.dy.toInt()];

  int? _availablePrice(Offset slot, DateTime now) {
    if (_booked.contains(slot) ||
        _otherLocked.containsKey(slot) ||
        _otherSelecting.contains(slot) ||
        _isPast(slot.dy.toInt(), now)) {
      return null;
    }
    return _price(slot);
  }

  int? _windowPrice(int row, int firstColumn, int count, DateTime now) {
    var total = 0;
    for (var col = firstColumn; col < firstColumn + count; col++) {
      final price = _availablePrice(
        Offset(row.toDouble(), col.toDouble()),
        now,
      );
      if (price == null) return null;
      total += price;
    }
    return total;
  }

  List<SlotSuggestion> _findSuggestions(
    int firstColumn,
    int count,
    bool cheapestFirst,
  ) {
    final found = <SlotSuggestion>[];
    final now = _courtTime;
    for (var col = firstColumn; col + count <= _slotCount; col++) {
      SlotSuggestion? best;
      for (var row = 0; row < _courts.length; row++) {
        final price = _windowPrice(row, col, count, now);
        if (price != null && (best == null || price < best.price)) {
          best = (
            field: _courts[row],
            firstColumn: col,
            slotCount: count,
            price: price,
          );
        }
      }
      if (best != null) found.add(best);
    }
    if (cheapestFirst) {
      found.sort((a, b) {
        final byPrice = a.price.compareTo(b.price);
        return byPrice == 0 ? a.firstColumn.compareTo(b.firstColumn) : byPrice;
      });
    }
    return found.take(6).toList();
  }

  Future<void> _openSuggestions() async {
    final choice = await showModalBottomSheet<SlotSuggestion>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => SlotSuggestionsSheet(
        date: _selectedDate,
        times: _times,
        findSuggestions: _findSuggestions,
      ),
    );
    if (!mounted || choice == null) return;

    _selection.clearSlots();
    await _loadSchedule();
    if (!mounted || _error != null) return;

    final row = _courts.indexOf(choice.field);
    final price = row < 0
        ? null
        : _windowPrice(
            row,
            choice.firstColumn,
            choice.slotCount,
            _courtTime,
          );
    if (price == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Khung giờ vừa thay đổi. Hãy chọn giờ khác.'),
        ),
      );
      return;
    }
    _selection.replaceSlots({
      for (var col = choice.firstColumn;
          col < choice.firstColumn + choice.slotCount;
          col++)
        Offset(row.toDouble(), col.toDouble()),
    });
    _continue(price.toDouble());
  }

  Future<void> _continue(double total) async {
    if (_locking) return;
    final selected = Set<Offset>.of(_selection.selectedSlots);
    final now = _courtTime;
    if (selected.any((slot) => _isPast(slot.dy.toInt(), now))) {
      _selection.clearSlots();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Giờ đã chọn đã qua. Hãy chọn khung giờ mới.'),
        ),
      );
      return;
    }

    DateTime? lockExpiresAt;
    if (_realtimeEnabled) {
      setState(() => _locking = true);
      final lockRes = await _holdRepository.lockSlots(
        clubId: widget.id,
        bookingDate: _selectedDateKey,
        clientId: _clientId,
        slots: _selectedSlotPayload(),
      );
      if (!mounted) return;
      setState(() => _locking = false);

      if (!lockRes.success) {
        if (lockRes.holds.isNotEmpty) {
          _applyHoldEntries(lockRes.holds);
        }
        unawaited(_refreshBookedSlotsSilently());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              lockRes.message ??
                  'Khung giờ đã có người khác chọn hoặc tạm khóa.',
            ),
          ),
        );
        return;
      }

      lockExpiresAt = lockRes.expiresAt;
      _inCheckout = true;
      _presenceHeartbeat?.cancel();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã tạm khóa khung giờ trong 10 phút.'),
          duration: Duration(seconds: 2),
        ),
      );
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingInfoScreen(
          selectedDate: _selectedDate,
          selectedSlots: selected,
          courts: _courts,
          timeSlots: _times,
          totalCost: total,
          nameSan: widget.nameSan,
          diaChi: widget.diaChi,
          idSan: widget.id,
          lockExpiresAt: lockExpiresAt,
        ),
      ),
    );

    if (!mounted) return;
    if (_realtimeEnabled) {
      _inCheckout = false;
      await _holdRepository.releaseHolds(
        clubId: widget.id,
        bookingDate: _selectedDateKey,
        clientId: _clientId,
        includeLocked: true,
      );
      _syncPresenceHeartbeat();
      unawaited(_refreshBookedSlotsSilently());
    }
  }

  void _openRecurring() {
    final selected = _selection.selectedSlots.toList()
      ..sort((a, b) => a.dy.compareTo(b.dy));
    if (selected.isEmpty) return;
    final first = selected.first;
    final canRepeat = selected.length <= 8 &&
        selected.indexed.every(
          (entry) =>
              entry.$2.dx == first.dx &&
              entry.$2.dy == first.dy + entry.$1 &&
              !_isPast(entry.$2.dy.toInt(), _courtTime),
        );
    if (!canRepeat) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chọn các ô liền nhau trên cùng một sân con, tối đa 4 giờ.',
          ),
        ),
      );
      return;
    }
    final date = DateFormat('yyyy-MM-dd');
    final request = WeeklyBookingRequest(
      clubId: widget.id,
      fieldName: _courts[first.dx.toInt()],
      firstDate: date.format(_selectedDate),
      untilDate: date.format(_selectedDate.add(const Duration(days: 49))),
      timeStart: _times[first.dy.toInt()],
      durationMinutes: selected.length * 30,
    );
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => RecurringBookingScreen(
              clubName: widget.nameSan,
              request: request,
            ),
          ),
        )
        .then((_) {
          if (mounted) _loadSchedule();
        });
  }

  String _formatDuration(int minutes) {
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (hours == 0) return '${mins}p';
    return '${hours}h${mins.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error case final error?) {
      body = AppErrorView(message: error, onRetry: _loadSchedule);
    } else if (_courts.isEmpty) {
      body = AppEmptyView(
        icon: Icons.event_busy_outlined,
        message: '${widget.nameSan} hiện chưa có khung giờ mở đặt.',
      );
    } else {
      body = ListenableBuilder(
        listenable: _selection,
        builder: (context, _) => _schedule(context),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Đặt lịch')),
      body: SafeArea(child: body),
    );
  }

  Widget _schedule(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = _courtTime;
    final preferred = widget.preferredField;
    final selected = _selection.selectedSlots;
    final total = selected.fold<int>(0, (sum, slot) => sum + _price(slot)!);
    final minutes = selected.length * 30;
    final isDesktop = AppBreakpoints.isDesktop(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: ResponsiveCenter(
            maxWidth: 1220,
            heightFactor: 1,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.nameSan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (preferred != null && preferred.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              _courts.contains(preferred)
                                  ? 'Sân lần trước · $preferred'
                                  : 'Sân $preferred hiện chưa mở đặt. Bạn có thể chọn sân khác tại cơ sở này.',
                              style: text.bodySmall?.copyWith(
                                color: _courts.contains(preferred)
                                    ? AppColors.primaryDark
                                    : AppColors.warning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _selectDate,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.calendar_today_outlined, size: 17),
                      label: Text(
                        DateFormat('dd-MM-yyyy').format(_selectedDate),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _openSuggestions,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primarySoft,
                        foregroundColor: AppColors.primaryDark,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('Tìm giờ trống'),
                    ),
                    const SizedBox(width: 4),
                    _legend(
                      color: AppColors.slotFree,
                      borderColor: AppColors.slotFreeBorder,
                      label: 'Trống',
                    ),
                    _legend(
                      color: AppColors.slotBooked,
                      borderColor: AppColors.slotBookedBorder,
                      label: 'Đã đặt',
                    ),
                    _legend(
                      color: const Color(0xFFFFF3E0),
                      borderColor: const Color(0xFFFB8C00),
                      label: 'Đang chọn',
                    ),
                    _legend(
                      color: const Color(0xFFEDE7F6),
                      borderColor: const Color(0xFF5E35B1),
                      label: 'Tạm khóa 10p',
                    ),
                    _legend(
                      color: AppColors.slotClosed,
                      borderColor: AppColors.border,
                      label: 'Tạm đóng',
                    ),
                    _legend(
                      color: AppColors.slotSelected,
                      borderColor: AppColors.slotSelected,
                      label: 'Đã chọn',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ResponsiveCenter(
            maxWidth: 1220,
            padding: EdgeInsets.all(isDesktop ? 16 : 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: DataTable(
                      headingRowHeight: 42,
                      dataRowMinHeight: 46,
                      dataRowMaxHeight: 46,
                      horizontalMargin: 14,
                      columnSpacing: 8,
                      dividerThickness: 0.6,
                      headingRowColor: const WidgetStatePropertyAll(
                        AppColors.surfaceMuted,
                      ),
                      headingTextStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                      columns: [
                        const DataColumn(label: Text('Sân')),
                        for (final time in _times.take(_slotCount))
                          DataColumn(label: Text(time)),
                      ],
                      rows: [
                        for (var row = 0; row < _courts.length; row++)
                          DataRow(
                            cells: [
                              // QUAN TRỌNG: giữ `Text` làm child trực tiếp của
                              // `DataCell` đầu tiên để tương thích tuyệt đối với suite test.
                              DataCell(
                                Text(
                                  _courts[row],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDeep,
                                  ),
                                ),
                              ),
                              for (var col = 0; col < _slotCount; col++)
                                _cell(row, col, now),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
            boxShadow: [
              BoxShadow(
                color: Color(0x0D0F172A),
                blurRadius: 14,
                offset: Offset(0, -3),
              ),
            ],
          ),
          child: ResponsiveCenter(
            maxWidth: 1220,
            heightFactor: 1,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        'Thời gian: ${_formatDuration(minutes)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Tổng tiền: ${NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(total)}',
                      style: text.titleMedium?.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: selected.isEmpty ? null : _openRecurring,
                        icon: const Icon(Icons.event_repeat_rounded, size: 18),
                        label: const Text('Lặp hằng tuần'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: selected.isEmpty || _locking
                            ? null
                            : () => _continue(total.toDouble()),
                        child: Text(_locking ? 'Đang khóa...' : 'Tiếp theo'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  DataCell _cell(int row, int col, DateTime now) {
    final slot = Offset(row.toDouble(), col.toDouble());
    final booked = _booked.contains(slot);
    final otherLocked = _otherLocked.containsKey(slot);
    final otherSelecting = _otherSelecting.contains(slot);
    final open = _availablePrice(slot, now) != null;
    final selected = _selection.isSelected(row, col);

    final (Color bg, Color border) = selected
        ? (AppColors.slotSelected, AppColors.slotSelected)
        : booked
            ? (AppColors.slotBooked, AppColors.slotBookedBorder)
            : otherLocked
                ? (const Color(0xFFEDE7F6), const Color(0xFF5E35B1))
                : otherSelecting
                    ? (const Color(0xFFFFF3E0), const Color(0xFFFB8C00))
                    : open
                        ? (AppColors.slotFree, AppColors.slotFreeBorder)
                        : (AppColors.slotClosed, AppColors.border);

    return DataCell(
      Semantics(
        label: '${_courts[row]} · ${_times[col]}',
        selected: selected,
        enabled: open || selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 42,
          height: 32,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
          ),
          alignment: Alignment.center,
          child: selected
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : booked
                  ? const Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: Color(0xFFDC2626),
                    )
                  : otherLocked
                      ? const Icon(
                          Icons.lock_clock,
                          size: 14,
                          color: Color(0xFF5E35B1),
                        )
                      : otherSelecting
                          ? const Icon(
                              Icons.person_rounded,
                              size: 14,
                              color: Color(0xFFE65100),
                            )
                          : null,
        ),
      ),
      onTap: open || selected || otherLocked || otherSelecting
          ? () => _toggleSlot(row, col)
          : null,
    );
  }

  Widget _legend({
    required Color color,
    required Color borderColor,
    required String label,
  }) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: borderColor),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      );
}
