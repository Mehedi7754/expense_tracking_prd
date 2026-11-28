import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/location_service.dart';
import '../../core/widgets/location_pin_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../state/attendance_settings_provider.dart';
import '../../state/user_management_provider.dart';

class AttendanceSettingsScreen extends ConsumerStatefulWidget {
  const AttendanceSettingsScreen({super.key});

  @override
  ConsumerState<AttendanceSettingsScreen> createState() =>
      _AttendanceSettingsScreenState();
}

class _AttendanceSettingsScreenState
    extends ConsumerState<AttendanceSettingsScreen> {
  late String _deductionType;
  late bool _isDeductionEnabled;
  late double _fullDayDeductionAmount;
  late double _halfDayDeductionAmount;
  late int _gracePeriodMinutes;
  late double _geofenceRadius;
  late bool _isGeofenceEnforced;

  final TextEditingController _fullDayCtrl = TextEditingController();
  final TextEditingController _halfDayCtrl = TextEditingController();
  final TextEditingController _gracePeriodCtrl = TextEditingController();
  final TextEditingController _officeNameCtrl = TextEditingController();
  final TextEditingController _officeAddressCtrl = TextEditingController();
  final TextEditingController _officeLatCtrl = TextEditingController();
  final TextEditingController _officeLngCtrl = TextEditingController();
  final TextEditingController _radiusCtrl = TextEditingController();

  bool _saving = false;
  bool _initialized = false;
  bool _isAcquiringLocation = false;
  bool _hasEditedGeofence = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final settingsAsync = ref.read(attendanceSettingsProvider);
      final s = settingsAsync.value ?? const AttendanceSettingsState();
      _deductionType = s.deductionType;
      _isDeductionEnabled = s.isDeductionEnabled;
      _fullDayDeductionAmount = s.fullDayDeductionAmount;
      _halfDayDeductionAmount = s.halfDayDeductionAmount;
      _gracePeriodMinutes = s.gracePeriodMinutes;
      _geofenceRadius = s.geofenceRadiusMeters;
      _isGeofenceEnforced = s.isGeofenceEnforced;

      _fullDayCtrl.text = _fullDayDeductionAmount.toStringAsFixed(1);
      _halfDayCtrl.text = _halfDayDeductionAmount.toStringAsFixed(1);
      _gracePeriodCtrl.text = _gracePeriodMinutes.toString();
      _officeNameCtrl.text = s.officeName;
      _officeAddressCtrl.text = s.officeAddress;
      _officeLatCtrl.text = s.officeLatitude.toStringAsFixed(6);
      _officeLngCtrl.text = s.officeLongitude.toStringAsFixed(6);
      _radiusCtrl.text = _geofenceRadius.toStringAsFixed(0);

      _initialized = true;
    }
  }

  @override
  void dispose() {
    _fullDayCtrl.dispose();
    _halfDayCtrl.dispose();
    _gracePeriodCtrl.dispose();
    _officeNameCtrl.dispose();
    _officeAddressCtrl.dispose();
    _officeLatCtrl.dispose();
    _officeLngCtrl.dispose();
    _radiusCtrl.dispose();
    super.dispose();
  }

  String _hourLabel(int h) {
    final cleanH = ((h % 24) + 24) % 24;
    final period = cleanH < 12 ? 'AM' : 'PM';
    final displayH = cleanH == 0 ? 12 : (cleanH > 12 ? cleanH - 12 : cleanH);
    return '$displayH:00 $period';
  }

  String _dayShort(int dayIndex) {
    switch (dayIndex) {
      case 1:
        return 'Mon';
      case 2:
        return 'Tue';
      case 3:
        return 'Wed';
      case 4:
        return 'Thu';
      case 5:
        return 'Fri';
      case 6:
        return 'Sat';
      case 7:
        return 'Sun';
      default:
        return '';
    }
  }

  Future<void> _acquireCurrentGpsLocation() async {
    setState(() => _isAcquiringLocation = true);
    try {
      final res = await LocationService.getCurrentCoordinates();
      if (res.isSuccess && res.latitude != null && res.longitude != null) {
        setState(() {
          _officeLatCtrl.text = res.latitude!.toStringAsFixed(6);
          _officeLngCtrl.text = res.longitude!.toStringAsFixed(6);
          if (res.addressText.isNotEmpty) {
            _officeAddressCtrl.text = res.addressText;
          }
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Acquired device GPS: ${res.latitude!.toStringAsFixed(4)}, ${res.longitude!.toStringAsFixed(4)}'),
              backgroundColor: const Color(0xFF10B981),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.errorMessage ?? 'Could not acquire GPS location'),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isAcquiringLocation = false);
    }
  }

  Future<void> _saveDeductions() async {
    final lat = double.tryParse(_officeLatCtrl.text.trim());
    final lng = double.tryParse(_officeLngCtrl.text.trim());
    final radius = double.tryParse(_radiusCtrl.text.trim());
    if (lat == null || !lat.isFinite || lat < -90 || lat > 90 ||
        lng == null || !lng.isFinite || lng < -180 || lng > 180 ||
        radius == null || !radius.isFinite || radius < 25 || radius > 5000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Enter valid office coordinates and a radius from 25 to 5000 m.'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    setState(() => _saving = true);
    final fullVal = double.tryParse(_fullDayCtrl.text) ?? _fullDayDeductionAmount;
    final halfVal = double.tryParse(_halfDayCtrl.text) ?? _halfDayDeductionAmount;
    final graceVal = int.tryParse(_gracePeriodCtrl.text) ?? _gracePeriodMinutes;
    final currentSettings = ref.read(attendanceSettingsProvider).value ?? const AttendanceSettingsState();

    final officeName = _officeNameCtrl.text.trim().isNotEmpty ? _officeNameCtrl.text.trim() : currentSettings.officeName;
    final officeAddress = _officeAddressCtrl.text.trim().isNotEmpty ? _officeAddressCtrl.text.trim() : currentSettings.officeAddress;

    final updated = currentSettings.copyWith(
      deductionType: _deductionType,
      isDeductionEnabled: _isDeductionEnabled,
      fullDayDeductionAmount: fullVal,
      halfDayDeductionAmount: halfVal,
      gracePeriodMinutes: graceVal,
      officeLatitude: lat,
      officeLongitude: lng,
      officeName: officeName,
      officeAddress: officeAddress,
      geofenceRadiusMeters: radius,
      isGeofenceEnforced: _isGeofenceEnforced,
    );

    try {
      await ref.read(attendanceSettingsProvider.notifier).updateSettings(updated);
      _hasEditedGeofence = false;
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save office location to the server. Try again.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
      return;
    }
    if (mounted) setState(() => _saving = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Attendance, Geofence & Shift Settings Saved Successfully!'),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showShiftDialog({AttendanceShift? existingShift}) {
    final isEditing = existingShift != null;
    final nameCtrl = TextEditingController(text: existingShift?.name ?? 'New Shift');
    int startH = existingShift?.morningStartHour ?? 9;
    int breakStartH = existingShift?.breakStartHour ?? existingShift?.morningEndHour ?? 13;
    int breakEndH = existingShift?.breakEndHour ?? existingShift?.afternoonStartHour ?? 14;
    int endH = existingShift?.afternoonEndHour ?? 18;
    List<int> weekendDays = List<int>.from(existingShift?.weekendDays ?? [5, 6]);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              top: 20,
              left: 20,
              right: 20,
            ),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isEditing ? 'Edit Shift Schedule' : 'Create Custom Shift',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          letterSpacing: -0.3,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      if (isEditing && !existingShift.isDefault)
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
                          tooltip: 'Delete Shift',
                          onPressed: () {
                            Navigator.pop(ctx);
                            _confirmDeleteShift(existingShift);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Shift Name Input
                  TextField(
                    controller: nameCtrl,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      labelText: 'Shift Title',
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                      hintText: 'e.g. Early Morning / Remote Shift',
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Shift Working Hours',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Timing Pickers: From Time & To Time
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Shift Start (From)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF4F46E5))),
                              const SizedBox(height: 2),
                              DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  value: startH,
                                  isExpanded: true,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                  items: List.generate(24, (h) => h).map((h) {
                                    return DropdownMenuItem<int>(
                                      value: h,
                                      child: Text(_hourLabel(h)),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setDlgState(() {
                                        startH = val;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Shift End (To)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF10B981))),
                              const SizedBox(height: 2),
                              DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  value: endH,
                                  isExpanded: true,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                  items: List.generate(24, (h) => h).map((h) {
                                    return DropdownMenuItem<int>(
                                      value: h,
                                      child: Text(_hourLabel(h)),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setDlgState(() {
                                        endH = val;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Break Time Selection (From & To)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.coffee_rounded, size: 16, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 6),
                            Text(
                              'Break Time Selection',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lunch & rest break interval (replaces midday cutoff locks)',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF0F172A) : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Break From', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFF59E0B))),
                                    DropdownButtonHideUnderline(
                                      child: DropdownButton<int>(
                                        value: breakStartH,
                                        isExpanded: true,
                                        style: TextStyle(fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 13),
                                        items: List.generate(24, (h) => h).map((h) => DropdownMenuItem<int>(value: h, child: Text(_hourLabel(h)))).toList(),
                                        onChanged: (val) {
                                          if (val != null) setDlgState(() => breakStartH = val);
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF0F172A) : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Break To', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF10B981))),
                                    DropdownButtonHideUnderline(
                                      child: DropdownButton<int>(
                                        value: breakEndH,
                                        isExpanded: true,
                                        style: TextStyle(fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 13),
                                        items: List.generate(24, (h) => h).map((h) => DropdownMenuItem<int>(value: h, child: Text(_hourLabel(h)))).toList(),
                                        onChanged: (val) {
                                          if (val != null) setDlgState(() => breakEndH = val);
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Weekend / Off-Days for this Shift
                  Text(
                    'Shift Weekly Off-Days',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(7, (idx) {
                      final dayIdx = idx + 1;
                      final isSelected = weekendDays.contains(dayIdx);
                      return FilterChip(
                        selected: isSelected,
                        label: Text(_dayShort(dayIdx)),
                        selectedColor: const Color(0xFF4F46E5),
                        checkmarkColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: isSelected
                                ? const Color(0xFF4F46E5)
                                : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                          ),
                        ),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          color: isSelected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)),
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (val) {
                          setDlgState(() {
                            if (val) {
                              if (!weekendDays.contains(dayIdx)) weekendDays.add(dayIdx);
                            } else {
                              weekendDays.remove(dayIdx);
                            }
                          });
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 26),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            side: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : const Color(0xFF334155),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            final name = nameCtrl.text.trim();
                            if (name.isEmpty) return;

                            final shift = AttendanceShift(
                              id: isEditing ? existingShift.id : 'shift_${DateTime.now().millisecondsSinceEpoch}',
                              name: name,
                              morningStartHour: startH,
                              morningEndHour: breakStartH,
                              afternoonStartHour: breakEndH,
                              afternoonEndHour: endH,
                              breakStartHour: breakStartH,
                              breakEndHour: breakEndH,
                              weekendDays: weekendDays,
                              isDefault: isEditing ? existingShift.isDefault : false,
                            );

                            ref.read(attendanceSettingsProvider.notifier).addOrUpdateShift(shift);
                            Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Shift "${shift.name}" saved! Break: ${_hourLabel(breakStartH)} – ${_hourLabel(breakEndH)}'),
                                  backgroundColor: const Color(0xFF10B981),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(isEditing ? 'Save Changes' : 'Create Shift', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _confirmDeleteShift(AttendanceShift shift) {
    if (shift.isDefault) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot delete the default shift!'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete "${shift.name}"?', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: const Text(
          'Deleting this shift will automatically reassign all affected employees to the Default Shift.',
          style: TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(attendanceSettingsProvider.notifier).deleteShift(shift.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Shift "${shift.name}" deleted and users reassigned.'),
                    backgroundColor: const Color(0xFF10B981),
                  ),
                );
              }
            },
            child: const Text('Delete Shift', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settingsAsync = ref.watch(attendanceSettingsProvider);

    ref.listen<AsyncValue<AttendanceSettingsState>>(attendanceSettingsProvider, (prev, next) {
      final s = next.value;
      if (s != null && !_hasEditedGeofence && mounted) {
        setState(() {
          _geofenceRadius = s.geofenceRadiusMeters;
          _isGeofenceEnforced = s.isGeofenceEnforced;
          _radiusCtrl.text = s.geofenceRadiusMeters.toStringAsFixed(0);
          _officeLatCtrl.text = s.officeLatitude.toStringAsFixed(6);
          _officeLngCtrl.text = s.officeLongitude.toStringAsFixed(6);
          _officeNameCtrl.text = s.officeName;
          _officeAddressCtrl.text = s.officeAddress;
        });
      }
    });

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Shift & Attendance Settings',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            letterSpacing: -0.3,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _buildStickySaveButton(isDark),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading settings: $e')),
        data: (settings) {
          final users = ref.watch(userManagementProvider);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info banner
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [const Color(0xFF1E1B4B), const Color(0xFF0F172A)]
                          : [const Color(0xFFEEF2FF), Colors.white],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF6366F1).withValues(alpha: isDark ? 0.4 : 0.25),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.06),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4F46E5).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.access_time_filled_rounded, color: Color(0xFF4F46E5), size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Shift & Schedule Management',
                              style: TextStyle(
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Each shift controls its own From / Cutoff / To hours and specific weekly off-days, assigned individually to employees.',
                        style: TextStyle(
                          color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // SECTION 1: Configured Shifts
                _buildCardContainer(
                  isDark: isDark,
                  title: '1. Configured Shifts (${settings.shifts.length})',
                  subtitle: 'Manage working hours, session cutoff times, and weekly rest days per shift.',
                  child: Column(
                    children: [
                      ...settings.shifts.map((shift) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: shift.isDefault
                                  ? const Color(0xFF4F46E5).withValues(alpha: 0.5)
                                  : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                              width: shift.isDefault ? 1.5 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (isDark ? Colors.black : const Color(0xFF64748B)).withValues(alpha: isDark ? 0.2 : 0.04),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Shift Header: Name + Badge on Left, Action buttons on Right
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4F46E5).withValues(alpha: isDark ? 0.25 : 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      shift.isDefault ? Icons.auto_awesome_rounded : Icons.schedule_rounded,
                                      color: const Color(0xFF4F46E5),
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Wrap(
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                          shift.name,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                            letterSpacing: -0.2,
                                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                                          ),
                                        ),
                                        if (shift.isDefault)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF4F46E5).withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'Default',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF4F46E5),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined, size: 18),
                                        onPressed: () => _showShiftDialog(existingShift: shift),
                                        tooltip: 'Edit Shift',
                                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                        padding: const EdgeInsets.all(6),
                                      ),
                                      if (!shift.isDefault)
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                                          onPressed: () => _confirmDeleteShift(shift),
                                          tooltip: 'Delete Shift',
                                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                          padding: const EdgeInsets.all(6),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Timing summary banner
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF0F172A).withValues(alpha: 0.6) : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Shift: ${_hourLabel(shift.morningStartHour)} → ${_hourLabel(shift.afternoonEndHour)} • Break: ${_hourLabel(shift.breakStartHour)} – ${_hourLabel(shift.breakEndHour)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              LayoutBuilder(
                                builder: (ctx, constraints) {
                                  final morning = _sessionChip(
                                    '☀️ Morning',
                                    '${_hourLabel(shift.morningStartHour)} – ${_hourLabel(shift.breakStartHour)}',
                                    const Color(0xFF4F46E5),
                                    isDark: isDark,
                                  );
                                  final breakChip = _sessionChip(
                                    '☕ Break',
                                    '${_hourLabel(shift.breakStartHour)} – ${_hourLabel(shift.breakEndHour)}',
                                    const Color(0xFFF59E0B),
                                    isDark: isDark,
                                  );
                                  final afternoon = _sessionChip(
                                    '🌙 Afternoon',
                                    '${_hourLabel(shift.breakEndHour)} – ${_hourLabel(shift.afternoonEndHour)}',
                                    const Color(0xFF10B981),
                                    isDark: isDark,
                                  );

                                  return Column(
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(child: morning),
                                          const SizedBox(width: 8),
                                          Expanded(child: breakChip),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      afternoon,
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Icon(
                                    Icons.beach_access_rounded,
                                    size: 13,
                                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Off-Days:',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: shift.weekendDays.isEmpty
                                        ? Text(
                                            'None',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                                            ),
                                          )
                                        : Wrap(
                                            spacing: 4,
                                            runSpacing: 4,
                                            children: shift.weekendDays.map((d) {
                                              return Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: isDark
                                                      ? const Color(0xFF334155)
                                                      : const Color(0xFFF1F5F9),
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: isDark ? const Color(0xFF475569) : const Color(0xFFE2E8F0),
                                                    width: 0.8,
                                                  ),
                                                ),
                                                child: Text(
                                                  _dayShort(d),
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _showShiftDialog(),
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                          label: const Text('Add Custom Shift', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            side: BorderSide(
                              color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // SECTION 2: Salary Deduction Options
                _buildCardContainer(
                  isDark: isDark,
                  title: '2. Salary Deduction Rules',
                  subtitle: 'Configure automatic payroll cuts for missed sign-outs and unexcused absences.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Master Deduction Toggle
                      Container(
                        decoration: BoxDecoration(
                          color: _isDeductionEnabled
                              ? (isDark ? const Color(0xFF064E3B).withValues(alpha: 0.35) : const Color(0xFFF0FDF4))
                              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _isDeductionEnabled
                                ? const Color(0xFF10B981).withValues(alpha: 0.5)
                                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: SwitchListTile.adaptive(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          title: Text(
                            'Enable Salary Deductions',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          subtitle: Text(
                            _isDeductionEnabled
                                ? 'Active: Missed morning or evening sign-outs will apply salary deductions.'
                                : 'Turned OFF: No salary deductions will be applied for attendance misses.',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                          value: _isDeductionEnabled,
                          activeTrackColor: const Color(0xFF10B981),
                          onChanged: (val) => setState(() => _isDeductionEnabled = val),
                        ),
                      ),

                      if (!_isDeductionEnabled) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF3B82F6).withValues(alpha: 0.3)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.shield_outlined, color: Color(0xFF3B82F6), size: 18),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Salary deductions are turned OFF. Employees will receive 100% of their base salary regardless of attendance punch records.',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF3B82F6), fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 16),
                        Text(
                          'Deduction Calculation Mode',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 8),

                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _deductionType = 'rate_based'),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _deductionType == 'rate_based'
                                        ? const Color(0xFF4F46E5).withValues(alpha: isDark ? 0.35 : 0.12)
                                        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _deductionType == 'rate_based'
                                          ? const Color(0xFF4F46E5)
                                          : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                      width: _deductionType == 'rate_based' ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            _deductionType == 'rate_based' ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                            size: 15,
                                            color: _deductionType == 'rate_based' ? const Color(0xFF4F46E5) : Colors.grey,
                                          ),
                                          const SizedBox(width: 6),
                                          const Text('Rate-Based', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Daily multiplier (e.g. 0.5 = 50% cut)',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _deductionType = 'fixed_amount'),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _deductionType == 'fixed_amount'
                                        ? const Color(0xFF4F46E5).withValues(alpha: isDark ? 0.35 : 0.12)
                                        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _deductionType == 'fixed_amount'
                                          ? const Color(0xFF4F46E5)
                                          : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                      width: _deductionType == 'fixed_amount' ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            _deductionType == 'fixed_amount' ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                            size: 15,
                                            color: _deductionType == 'fixed_amount' ? const Color(0xFF4F46E5) : Colors.grey,
                                          ),
                                          const SizedBox(width: 6),
                                          const Text('Fixed Amount', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Fixed BDT amount (e.g. ৳500)',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Inputs for Half Day & Full Day
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _deductionType == 'rate_based' ? 'Half Day / Missed Sign-out' : 'Half Day Deduction',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _deductionType == 'rate_based' ? 'Default 0.5 (50% day pay)' : 'Fixed ৳ cut per miss',
                                    style: TextStyle(fontSize: 10, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _halfDayCtrl,
                                    keyboardType: TextInputType.number,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                    decoration: InputDecoration(
                                      hintText: _deductionType == 'rate_based' ? '0.5' : '500',
                                      prefixText: _deductionType == 'rate_based' ? '' : '৳ ',
                                      suffixText: _deductionType == 'rate_based' ? ' days' : '',
                                      filled: true,
                                      fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                      ),
                                      isDense: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _deductionType == 'rate_based' ? 'Full Day Absence' : 'Full Day Deduction',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _deductionType == 'rate_based' ? 'Default 1.0 (100% day pay)' : 'Fixed ৳ cut for absent',
                                    style: TextStyle(fontSize: 10, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _fullDayCtrl,
                                    keyboardType: TextInputType.number,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                    decoration: InputDecoration(
                                      hintText: _deductionType == 'rate_based' ? '1.0' : '1000',
                                      prefixText: _deductionType == 'rate_based' ? '' : '৳ ',
                                      suffixText: _deductionType == 'rate_based' ? ' days' : '',
                                      filled: true,
                                      fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                      ),
                                      isDense: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),
                        
                        // Grace Period Input
                        Text(
                          'Late Check-in Grace Period',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Minutes allowed after shift start before marked as LATE (Default: 15)',
                          style: TextStyle(fontSize: 10, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: TextField(
                            controller: _gracePeriodCtrl,
                            keyboardType: TextInputType.number,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                            decoration: InputDecoration(
                              hintText: '15',
                              suffixText: ' minutes',
                              filled: true,
                              fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                              ),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // SECTION 3: Office Geofence & Location Settings
                _buildCardContainer(
                  isDark: isDark,
                  title: '3. Office Geofence & Boundary Radius',
                  subtitle: 'Configure company headquarters GPS centroid and allowable check-in radius for in-office attendance.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final lat = double.tryParse(_officeLatCtrl.text) ?? 23.8103;
                          final lng = double.tryParse(_officeLngCtrl.text) ?? 90.4125;
                          final pin = await LocationPinPicker.show(
                            context,
                            initialLocation: LatLng(lat, lng),
                            radiusMeters: _geofenceRadius,
                            title: 'Pin office location',
                          );
                          if (pin != null && mounted) {
                            setState(() {
                              _officeLatCtrl.text = pin.latitude.toStringAsFixed(6);
                              _officeLngCtrl.text = pin.longitude.toStringAsFixed(6);
                            });
                          }
                        },
                        icon: const Icon(Icons.location_on_outlined),
                        label: const Text('Select office pin on map'),
                      ),
                      const SizedBox(height: 12),
                      // Office Name & Address Inputs
                      Text(
                        'Office Name & Facility Title',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _officeNameCtrl,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText: 'e.g. Geospatial Works HQ',
                          prefixIcon: const Icon(Icons.apartment_rounded, size: 18, color: Color(0xFF4F46E5)),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                          ),
                          isDense: true,
                        ),
                      ),

                      const SizedBox(height: 14),

                      Text(
                        'Physical Office Address',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _officeAddressCtrl,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText: 'e.g. House 42, Road 11, Block D, Banani, Dhaka',
                          prefixIcon: const Icon(Icons.pin_drop_rounded, size: 18, color: Color(0xFF64748B)),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                          ),
                          isDense: true,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Coordinates Row (Lat & Lng)
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Latitude (°N/S)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: _officeLatCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                  decoration: InputDecoration(
                                    hintText: '23.7925',
                                    filled: true,
                                    fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                    ),
                                    isDense: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Longitude (°E/W)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: _officeLngCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                  decoration: InputDecoration(
                                    hintText: '90.4078',
                                    filled: true,
                                    fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                    ),
                                    isDense: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      // Set to Current GPS Location Button
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isAcquiringLocation ? null : _acquireCurrentGpsLocation,
                          icon: _isAcquiringLocation
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.my_location_rounded, size: 16, color: Color(0xFF4F46E5)),
                          label: Text(
                            _isAcquiringLocation ? 'Acquiring GPS...' : 'Use Current Device GPS Location',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF4F46E5)),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: const Color(0xFF4F46E5).withValues(alpha: 0.5)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Geofence Radius Setter
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Geofence Allowed Radius',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4F46E5).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_geofenceRadius.toInt()} Meters',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF4F46E5),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Employees checking in with Office mode must be within this perimeter distance.',
                        style: TextStyle(fontSize: 11, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 10),

                      // Radius Preset Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [50, 100, 200, 500, 1000, 1500, 2500].map((radiusMeters) {
                            final isSelected = (_geofenceRadius.toInt() == radiusMeters);
                            final labelStr = radiusMeters >= 1000 ? '${radiusMeters / 1000}km' : '${radiusMeters}m';
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(labelStr),
                                selected: isSelected,
                                selectedColor: const Color(0xFF4F46E5),
                                labelStyle: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)),
                                ),
                                onSelected: (_) {
                                  setState(() {
                                    _hasEditedGeofence = true;
                                    _geofenceRadius = radiusMeters.toDouble();
                                    _radiusCtrl.text = radiusMeters.toString();
                                  });
                                },
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Smooth Radius Slider (from 50m up to 2,500m in exact 50m steps)
                      Slider.adaptive(
                        value: _geofenceRadius.clamp(50.0, 2500.0),
                        min: 50.0,
                        max: 2500.0,
                        divisions: 49,
                        activeColor: const Color(0xFF4F46E5),
                        label: '${_geofenceRadius.toInt()}m',
                        onChanged: (val) {
                          final rounded = val.roundToDouble();
                          setState(() {
                            _hasEditedGeofence = true;
                            _geofenceRadius = rounded;
                            _radiusCtrl.text = rounded.toInt().toString();
                          });
                        },
                      ),

                      const SizedBox(height: 12),

                      // Geofence Enforcement Toggle
                      Container(
                        decoration: BoxDecoration(
                          color: _isGeofenceEnforced
                              ? (isDark ? const Color(0xFF1E1B4B).withValues(alpha: 0.5) : const Color(0xFFEEF2FF))
                              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _isGeofenceEnforced
                                ? const Color(0xFF4F46E5).withValues(alpha: 0.5)
                                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: SwitchListTile.adaptive(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          title: Text(
                            'Enforce Office Geofence Verification',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          subtitle: Text(
                            _isGeofenceEnforced
                                ? 'Active: In-office punches beyond ${_geofenceRadius.toInt()}m will be flagged as outside boundary.'
                                : 'Disabled: Office punches will not check proximity radius.',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                          value: _isGeofenceEnforced,
                          activeTrackColor: const Color(0xFF4F46E5),
                          onChanged: (val) => setState(() => _isGeofenceEnforced = val),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Preview summary card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.radar_rounded, color: Color(0xFF4F46E5), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Active Geofence: ${_geofenceRadius.toInt()}m circle around ${_officeNameCtrl.text.isNotEmpty ? _officeNameCtrl.text : "Office HQ"}. Distance will be calculated for every office check-in.',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _saveDeductions,
                          icon: _saving
                              ? const SizedBox(width: 16, height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.save_outlined, size: 18),
                          label: const Text('Save office location & radius'),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // SECTION 4: Employee Shift Assignments
                _buildCardContainer(
                  isDark: isDark,
                  title: '4. Employee Shift Assignment',
                  subtitle: 'Assign specific shifts to team members. Each employee follows their assigned shift schedule.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (users.isEmpty)
                        const Text('No employees found to assign.', style: TextStyle(fontSize: 12, color: Colors.grey))
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: users.length,
                          separatorBuilder: (_, __) => const Divider(height: 14),
                          itemBuilder: (ctx, idx) {
                            final user = users[idx];
                            final assignedShiftId = settings.userShifts[user.id] ?? 'shift_default';
                            final currentShift = settings.getShiftForUser(user.id);

                            return Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: const Color(0xFF4F46E5).withValues(alpha: 0.15),
                                  child: Text(
                                    user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        '${user.role.displayName} • Off: ${currentShift.weekendDays.map((d) => _dayShort(d)).join('/')}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: settings.shifts.any((s) => s.id == assignedShiftId) ? assignedShiftId : 'shift_default',
                                      isDense: true,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      ),
                                      items: settings.shifts.map((s) {
                                        return DropdownMenuItem<String>(
                                          value: s.id,
                                          child: Text(s.name),
                                        );
                                      }).toList(),
                                      onChanged: (newShiftId) {
                                        if (newShiftId != null) {
                                          ref.read(attendanceSettingsProvider.notifier).assignUserShift(user.id, newShiftId);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCardContainer({
    required bool isDark,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.0,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              letterSpacing: -0.2,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _sessionChip(String label, String time, Color color, {required bool isDark}) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: color),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              time,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : const Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickySaveButton(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.38),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FloatingActionButton.extended(
        onPressed: _saving ? null : _saveDeductions,
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        elevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        icon: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Icon(Icons.check_circle_rounded, size: 20),
        label: Text(
          _saving ? 'Saving...' : 'Save Settings',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }
}
