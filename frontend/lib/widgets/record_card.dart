library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/eb_record.dart';
import '../screens/add_record_screen.dart';
import '../services/api_service.dart';
import '../services/maps_service.dart';
import 'schedule_dialog.dart';

class RecordCard extends StatefulWidget {
  final EbRecord record;
  final VoidCallback onDeleted;
  final VoidCallback? onScheduleUpdated;
  final VoidCallback? onRecordUpdated;
  final int index;
  final bool initiallyExpanded;
  final String searchQuery;

  const RecordCard({
    super.key,
    required this.record,
    required this.onDeleted,
    this.onScheduleUpdated,
    this.onRecordUpdated,
    this.index = 0,
    this.initiallyExpanded = false,
    this.searchQuery = '',
  });

  @override
  State<RecordCard> createState() => _RecordCardState();
}

class _RecordCardState extends State<RecordCard> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  EbRecord get record => widget.record;

  String get _displayEbNumber {
    final q = widget.searchQuery.trim().toLowerCase();
    if (q.isEmpty || record.allEbNumbers.length <= 1) return record.ebNumber;
    final normQ = q.replaceAll(RegExp(r'[-\s]'), '');
    for (final eb in record.allEbNumbers) {
      final lower = eb.toLowerCase();
      final normEb = lower.replaceAll(RegExp(r'[-\s]'), '');
      if (lower.contains(q) || (normQ.isNotEmpty && normEb.contains(normQ))) {
        return eb;
      }
    }
    return record.ebNumber;
  }

  // ── Launch Google Maps navigation ──────────────────────────────────────
  Future<void> _navigate(BuildContext context) async {
    try {
      HapticFeedback.lightImpact();
      await MapsService.navigateTo(
        latitude: record.latitude,
        longitude: record.longitude,
        label: record.ebNumber,
      );
    } on MapsException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ── Copy EB Number to Clipboard ────────────────────────────────────────
  void _copyEbNumber(BuildContext context, [String? specificEb]) {
    final targetEb = specificEb ?? record.ebNumber;
    Clipboard.setData(ClipboardData(text: targetEb));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text('EB #$targetEb copied to clipboard'),
          ],
        ),
        backgroundColor: const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ── Copy GPS Coordinates ─────────────────────────────────────────────────
  void _copyCoordinates(BuildContext context) {
    final text = '${record.latitude.toStringAsFixed(6)}, ${record.longitude.toStringAsFixed(6)}';
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text('GPS Coordinates ($text) copied'),
          ],
        ),
        backgroundColor: const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ── Open Schedule Bottom Sheet ─────────────────────────────────────────
  void _openScheduler(BuildContext context) {
    HapticFeedback.selectionClick();
    ScheduleBottomSheet.show(
      context,
      record: record,
      onScheduled: () {
        if (widget.onScheduleUpdated != null) {
          widget.onScheduleUpdated!();
        }
      },
    );
  }

  // ── Open Edit Record Screen ──────────────────────────────────────────────
  Future<void> _openEdit(BuildContext context) async {
    HapticFeedback.selectionClick();
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => AddRecordScreen(
          recordToEdit: record,
          onRecordSaved: () {
            widget.onRecordUpdated?.call();
            widget.onScheduleUpdated?.call();
          },
        ),
      ),
    );
    if (updated == true) {
      widget.onRecordUpdated?.call();
      widget.onScheduleUpdated?.call();
    }
  }

  // ── Dial Consumer Mobile Number ─────────────────────────────────────────
  Future<void> _callNumber(BuildContext context, String number) async {
    HapticFeedback.lightImpact();
    final clean = number.replaceAll(RegExp(r'[^\d+]'), '');
    if (clean.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No valid phone number available to call.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: clean);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await launchUrl(uri);
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open phone dialer: ${e.toString()}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ── Confirm and delete ─────────────────────────────────────────────────
  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
            SizedBox(width: 10),
            Text('Delete Record?'),
          ],
        ),
        content: Text(
          'Are you sure you want to remove EB record #${record.ebNumber}? '
          'This location will no longer be available for navigation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || record.id == null) return;

    try {
      await ApiService.deleteRecord(record.id!);
      widget.onDeleted();
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), behavior: SnackBarBehavior.floating),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final savedDate = record.updatedAt ?? record.createdAt;
    final dateLabel = savedDate != null
        ? DateFormat('dd MMM • hh:mm a').format(savedDate.toLocal())
        : '—';

    final delayMs = (widget.index < 10 ? widget.index : 0) * 35;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 280 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: _isExpanded ? 0.08 : 0.04),
              blurRadius: _isExpanded ? 16 : 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: record.isToday
                ? const Color(0xFFF59E0B).withValues(alpha: 0.7)
                : (_isExpanded
                    ? const Color(0xFF93C5FD)
                    : const Color(0xFFE2E8F0)),
            width: record.isToday ? 1.5 : (_isExpanded ? 1.2 : 1),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _isExpanded = !_isExpanded);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── FRONT VIEW (Necessary details always visible) ────────
                    _buildFrontSummary(context),

                    // ── EXPANDED FULL DETAILS (Visible on click) ─────────────
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOutCubic,
                      child: _isExpanded
                          ? _buildExpandedDetails(context, dateLabel)
                          : const SizedBox.shrink(),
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

  // ── Front Summary View: EB #, Consumer Name, 1-Line Address, Quick Nav ───
  Widget _buildFrontSummary(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // 1. EB Number Pill
            InkWell(
              onTap: () => _copyEbNumber(context, _displayEbNumber),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF1565C0).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF1565C0).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.pin_rounded,
                      size: 13,
                      color: Color(0xFF1565C0),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _displayEbNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Color(0xFF1565C0),
                        letterSpacing: 0.3,
                      ),
                    ),
                    if (record.allEbNumbers.length > 1) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1565C0),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '+${record.allEbNumbers.length - 1}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(width: 8),

            // 2. Schedule Pill (if scheduled)
            if (record.isScheduled) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: record.isToday
                      ? const Color(0xFFFFFBEB)
                      : (record.isTomorrow
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFF5F3FF)),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: record.isToday
                        ? const Color(0xFFFDE68A)
                        : (record.isTomorrow
                            ? const Color(0xFFBFDBFE)
                            : const Color(0xFFDDD6FE)),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      record.isToday
                          ? Icons.bolt_rounded
                          : Icons.calendar_month_rounded,
                      size: 11,
                      color: record.isToday
                          ? const Color(0xFFD97706)
                          : const Color(0xFF2563EB),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      record.isToday
                          ? 'Today'
                          : (record.isTomorrow
                              ? 'Tomorrow'
                              : DateFormat('dd MMM').format(record.scheduledDate!.toLocal())),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: record.isToday
                            ? const Color(0xFFB45309)
                            : (record.isTomorrow
                                ? const Color(0xFF1D4ED8)
                                : const Color(0xFF6D28D9)),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 3. Zone Badge
            if (record.zone.isNotEmpty && record.zone != 'General') ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.layers_rounded, size: 10.5, color: Color(0xFF475569)),
                    const SizedBox(width: 3),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 80),
                      child: Text(
                        record.zone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const Spacer(),

            // 3. Quick Call Icon (One-click direct phone call)
            Tooltip(
              message: record.mobileNumber.isNotEmpty
                  ? 'Call ${record.mobileNumber}'
                  : 'No phone number registered',
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: record.mobileNumber.isNotEmpty
                      ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                      : const Color(0xFF94A3B8).withValues(alpha: 0.1),
                  padding: const EdgeInsets.all(7),
                  minimumSize: const Size(34, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.call_rounded,
                  size: 17,
                  color: record.mobileNumber.isNotEmpty
                      ? const Color(0xFF16A34A)
                      : const Color(0xFF94A3B8),
                ),
                onPressed: () {
                  if (record.mobileNumber.isNotEmpty) {
                    _callNumber(context, record.mobileNumber);
                  } else {
                    HapticFeedback.heavyImpact();
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Row(
                          children: [
                            Icon(
                              Icons.phone_disabled_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text('No phone number registered for this consumer.'),
                          ],
                        ),
                        backgroundColor: const Color(0xFF1E293B),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
            ),

            const SizedBox(width: 4),

            // 4. Quick Directions Icon (One-click navigation without expanding)
            Tooltip(
              message: 'Get Directions',
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0).withValues(alpha: 0.1),
                  padding: const EdgeInsets.all(7),
                  minimumSize: const Size(34, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(
                  Icons.directions_rounded,
                  size: 18,
                  color: Color(0xFF1565C0),
                ),
                onPressed: () => _navigate(context),
              ),
            ),

            const SizedBox(width: 6),

            // 5. Expand / Collapse Arrow
            AnimatedRotation(
              turns: _isExpanded ? 0.5 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        // Consumer Name
        Text(
          record.consumerName.isNotEmpty ? record.consumerName : 'Consumer (No Name)',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14.5,
            color: record.consumerName.isNotEmpty
                ? const Color(0xFF0F172A)
                : const Color(0xFF94A3B8),
            fontStyle: record.consumerName.isNotEmpty ? FontStyle.normal : FontStyle.italic,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),

        const SizedBox(height: 4),

        // 6. Address Snippet (1-Line Summary)
        if (record.address.isNotEmpty)
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 14,
                color: Color(0xFF64748B),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  record.address,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );
  }

  // ── Expanded View: Full Details, Landmark, GPS, Schedule & Actions ─────────
  Widget _buildExpandedDetails(BuildContext context, String dateLabel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const Divider(height: 1, thickness: 0.8, color: Color(0xFFE2E8F0)),
        const SizedBox(height: 12),

        // ── Zone / Sector ────────────────────────────────────────────────────
        Row(
          children: [
            const Icon(Icons.layers_rounded, size: 15, color: Color(0xFF0D47A1)),
            const SizedBox(width: 6),
            const Text(
              'Zone / Sector: ',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Text(
                record.zone.isNotEmpty ? record.zone : 'General',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1D4ED8),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // ── Multiple EB Services at this House (if > 1) ──────────────────────
        if (record.allEbNumbers.length > 1) ...[
          Row(
            children: [
              const Icon(Icons.electric_meter_outlined, size: 15, color: Color(0xFF0D47A1)),
              const SizedBox(width: 6),
              Text(
                'All EB Services (${record.allEbNumbers.length})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: record.allEbNumbers.map((eb) {
              return InkWell(
                onTap: () => _copyEbNumber(context, eb),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.pin_rounded, size: 12, color: Color(0xFF1565C0)),
                      const SizedBox(width: 4),
                      Text(
                        eb,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.copy_rounded, size: 11, color: Color(0xFF64748B)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
        ],

        // ── Full Street Address ──────────────────────────────────────────────
        if (record.address.isNotEmpty) ...[
          const Row(
            children: [
              Icon(
                Icons.home_work_outlined,
                size: 15,
                color: Color(0xFF0D47A1),
              ),
              SizedBox(width: 6),
              Text(
                'Full Service Address',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 21),
            child: Text(
              record.address,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF1E293B),
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        // ── Landmark / Notes ─────────────────────────────────────────────────
        if (record.landmarkNotes.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 16,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF78350F)),
                      children: [
                        const TextSpan(
                          text: 'Note: ',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextSpan(text: record.landmarkNotes),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // ── Scheduled Visit Banner with 'Change' action ──────────────────────
        if (record.isScheduled) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: record.isToday
                  ? const Color(0xFFFFFBEB)
                  : (record.isTomorrow
                      ? const Color(0xFFEFF6FF)
                      : const Color(0xFFF5F3FF)),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: record.isToday
                    ? const Color(0xFFFDE68A)
                    : (record.isTomorrow
                        ? const Color(0xFFBFDBFE)
                        : const Color(0xFFDDD6FE)),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  record.isToday ? Icons.bolt_rounded : Icons.schedule_rounded,
                  size: 15,
                  color: record.isToday
                      ? const Color(0xFFD97706)
                      : const Color(0xFF2563EB),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    record.isToday
                        ? '⚡ Visit Scheduled for Today'
                        : (record.isTomorrow
                            ? '📅 Visit Scheduled for Tomorrow'
                            : '📅 Visit: ${DateFormat('EEE, dd MMM yyyy').format(record.scheduledDate!.toLocal())}'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: record.isToday
                          ? const Color(0xFFB45309)
                          : (record.isTomorrow
                              ? const Color(0xFF1D4ED8)
                              : const Color(0xFF6D28D9)),
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => _openScheduler(context),
                  child: const Text(
                    'Change',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1565C0),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // ── GPS Coordinates & Saved Timestamp ────────────────────────────────
        Row(
          children: [
            InkWell(
              onTap: () => _copyCoordinates(context),
              borderRadius: BorderRadius.circular(6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.my_location_rounded,
                    size: 13,
                    color: Colors.green.shade600,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${record.latitude.toStringAsFixed(5)}, ${record.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.copy_rounded,
                    size: 11,
                    color: Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Text(
              'Saved: $dateLabel',
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // ── Consumer Mobile Number (Phone Icon with Direct Call) ─────────────
        if (record.mobileNumber.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.phone_in_talk_rounded,
                  size: 17,
                  color: Color(0xFF16A34A),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Consumer Mobile',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF15803D),
                      ),
                    ),
                    Text(
                      record.mobileNumber,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF14532D),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () => _callNumber(context, record.mobileNumber),
                  icon: const Icon(Icons.call, size: 13, color: Colors.white),
                  label: const Text(
                    'Call',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // ── Main Action: Full-Width Google Maps Directions Button ────────────
        InkWell(
          onTap: () => _navigate(context),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF0F3A78),
                  Color(0xFF1565C0),
                  Color(0xFF1E88E5),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1565C0).withValues(alpha: 0.22),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.directions_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                SizedBox(width: 8),
                Text(
                  'Get Directions (Google Maps)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 8),

        // ── Secondary Actions: Schedule first, then Edit, then Delete ────────
        Row(
          children: [
            // 1. Schedule Button (First)
            Expanded(
              flex: 4,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  side: const BorderSide(color: Color(0xFF1565C0)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _openScheduler(context),
                icon: Icon(
                  record.isScheduled
                      ? Icons.event_available_rounded
                      : Icons.edit_calendar_rounded,
                  size: 15,
                  color: const Color(0xFF1565C0),
                ),
                label: Text(
                  record.isScheduled ? 'Reschedule' : 'Schedule',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1565C0),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // 2. Edit Button (Second)
            Expanded(
              flex: 3,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _openEdit(context),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 15,
                  color: Color(0xFF475569),
                ),
                label: const Text(
                  'Edit',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // 3. Delete Button (Third)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                side: BorderSide(color: Colors.red.shade200),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _confirmDelete(context),
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 15,
                color: Colors.red.shade600,
              ),
              label: Text(
                'Delete',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.red.shade600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
