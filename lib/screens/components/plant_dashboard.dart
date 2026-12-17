import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plant_pal/api_service.dart';
import 'package:plant_pal/screens/components/pot_setup_guide.dart';

class PlantDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> plant;
  const PlantDashboardScreen({Key? key, required this.plant}) : super(key: key);

  @override
  State<PlantDashboardScreen> createState() => _PlantDashboardScreenState();
}

class _PlantDashboardScreenState extends State<PlantDashboardScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _moistureController;
  late Animation<double> _moistureAnimation;

  // Helper to format date/time
  String _formatDateTime(dynamic dt) {
    if (dt == null) return '';
    try {
      final date = DateTime.parse(dt.toString()).toLocal();
      final day = date.day;
      final month = _monthAbbr(date.month);
      final weekday = _weekdayName(date.weekday);
      final ordinal = _ordinal(day);
      return '$day$ordinal $month $weekday';
    } catch (_) {
      return dt.toString();
    }
  }

  String _monthAbbr(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[month - 1];
  }

  String _weekdayName(int weekday) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[weekday - 1];
  }

  String _ordinal(int n) {
    if (n >= 11 && n <= 13) return 'th';
    switch (n % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  bool autoMode = true;
  int soilMoisture = 0;
  String waterLevel = 'Good';
  String lastWatered = 'Never';
  String plantType = 'Leafy';
  String scheduleFrequency = 'Daily';
  late String _plantName;
  late String _plantNickname;
  bool _hasChanges = false;

  List<Map<String, dynamic>> waterLogs = [];
  List<Map<String, dynamic>> soilLogs = [];
  bool isLoadingLogs = true;
  String logsError = '';
  bool isPotConnected = false;
  DateTime? potLastSeenAt;
  bool isLoadingPotStatus = true;
  Timer? _potStatusTimer;
  bool isWateringNow = false;
  Timer? _refreshAfterWaterTimer;
  int waterDuration = 5;
  int manualWaterDuration = 5;
  static const List<int> _durationOptions = [1, 2, 5, 10, 15, 30];

  static String _formatTimeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt.toLocal());
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  static String _frequencyFromInterval(dynamic interval) {
    if (interval is num) {
      final days = interval.toInt();
      if (days == 0) return 'Off';
      if (days == 1) return 'Daily';
      if (days == 2) return 'Every 2 days';
      if (days == 7) return 'Weekly';
    }
    return 'Daily';
  }

  static int _intervalFromFrequency(String freq) {
    switch (freq) {
      case 'Off':
        return 0;
      case 'Every 2 days':
        return 2;
      case 'Weekly':
        return 7;
      case 'Daily':
      default:
        return 1;
    }
  }

  @override
  void initState() {
    super.initState();
    _plantName = widget.plant['name']?.toString() ?? 'Unknown Plant';
    _plantNickname = widget.plant['nickname']?.toString() ?? 'Plant Dashboard';
    final initialMoisture = widget.plant['soil_moisture'];
    if (initialMoisture is num) {
      soilMoisture = initialMoisture.toInt().clamp(0, 100);
    }
    scheduleFrequency = _frequencyFromInterval(widget.plant['waterInterval']);
    autoMode = scheduleFrequency != 'Off';
    final rawDuration = widget.plant['waterDuration'];
    if (rawDuration is num && rawDuration.toInt() >= 1) {
      waterDuration = rawDuration.toInt().clamp(1, 600);
    }
    manualWaterDuration = waterDuration;
    final rawLastSeen = widget.plant['lastSeenAt'];
    if (rawLastSeen != null) {
      try {
        final parsed = DateTime.parse(rawLastSeen.toString()).toLocal();
        potLastSeenAt = parsed;
        isPotConnected = DateTime.now().difference(parsed).inSeconds <= 90;
      } catch (_) {}
    }
    
    _fadeController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: Duration(milliseconds: 1000),
      vsync: this,
    );
    _moistureController = AnimationController(
      duration: Duration(milliseconds: 1500),
      vsync: this,
    );

    // Controllers will drive animations directly in builders.
    _moistureAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _moistureController, curve: Curves.easeOutCirc),
    );

    fetchLogs();
    _fetchPotStatus();
    _potStatusTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _fetchPotStatus(),
    );

    // Start UI animations (but wait to animate moisture until logs load).
    Future.delayed(Duration(milliseconds: 300), () {
      if (mounted) {
        _fadeController.forward();
        _slideController.forward();
        // Do NOT start _moistureController here — it will be started after logs are fetched
        // so the gauge animates from 0 to the loaded soil moisture value.
      }
    });
  }

  @override
  void dispose() {
    _potStatusTimer?.cancel();
    _refreshAfterWaterTimer?.cancel();
    _fadeController.dispose();
    _slideController.dispose();
    _moistureController.dispose();
    super.dispose();
  }

  Future<void> _showWaterNowSheet() async {
    if (!isPotConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pot is offline. Connect your pot to water now.'),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Setup',
            onPressed: () => showPotSetupGuide(context),
          ),
        ),
      );
      return;
    }

    int selectedDuration = manualWaterDuration;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, modalSetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Water Now',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Choose how long to run the pump.',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _durationOptions.map((secs) {
                      final isSelected = selectedDuration == secs;
                      return ChoiceChip(
                        label: Text('${secs}s'),
                        selected: isSelected,
                        selectedColor: Colors.blue[100],
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.blue[800] : Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          modalSetState(() => selectedDuration = secs);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            setState(() => manualWaterDuration = selectedDuration);
                            _triggerWaterNow(selectedDuration);
                          },
                          icon: const Icon(Icons.water_drop_rounded),
                          label: Text('Water (${selectedDuration}s)'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue[600],
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _triggerWaterNow(int durationSeconds) async {
    final plantId = widget.plant['_id']?.toString();
    if (plantId == null || plantId.isEmpty) return;

    HapticFeedback.mediumImpact();
    setState(() => isWateringNow = true);
    try {
      final payload = <String, dynamic>{
        'plant_id': plantId,
        'duration': durationSeconds,
      };
      final resp = await ApiService.waterNow(payload);
      if (!mounted) return;
      final duration = (resp.data is Map && resp.data['duration'] != null)
          ? resp.data['duration']
          : durationSeconds;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Watering queued (${duration}s)...'),
          backgroundColor: Colors.blue[600],
          behavior: SnackBarBehavior.floating,
        ),
      );
      _refreshAfterWaterTimer?.cancel();
      final waitSecs = (duration is num ? duration.toInt() : durationSeconds).clamp(1, 30) + 2;
      _refreshAfterWaterTimer = Timer(Duration(seconds: waitSecs), () {
        if (mounted) {
          fetchLogs();
          _fetchPotStatus();
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiService.extractErrorMessage(e, fallback: 'Failed to queue watering')),
          backgroundColor: Colors.red[600],
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => isWateringNow = false);
    }
  }

  Future<void> _fetchPotStatus() async {
    final plantId = widget.plant['_id']?.toString();
    if (plantId == null || plantId.isEmpty) {
      if (mounted) setState(() => isLoadingPotStatus = false);
      return;
    }
    try {
      final resp = await ApiService.getPotStatus(plantId);
      final data = resp.data;
      if (!mounted || data is! Map) return;
      final connected = data['connected'] == true;
      DateTime? lastSeen;
      if (data['lastSeenAt'] != null) {
        try {
          lastSeen = DateTime.parse(data['lastSeenAt'].toString()).toLocal();
        } catch (_) {}
      }
      setState(() {
        isPotConnected = connected;
        potLastSeenAt = lastSeen;
        isLoadingPotStatus = false;
      });
    } catch (_) {
      if (mounted) setState(() => isLoadingPotStatus = false);
    }
  }

  void _showScheduleSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        String selected = scheduleFrequency;
        int selectedDuration = waterDuration;
        return SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (context, modalSetState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Reschedule Watering',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Choose how often you want this plant to be watered.',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  SizedBox(height: 12),
                  RadioListTile<String>(
                    title: Text('Daily'),
                    value: 'Daily',
                    groupValue: selected,
                    onChanged: (v) => modalSetState(() => selected = v ?? 'Daily'),
                  ),
                  RadioListTile<String>(
                    title: Text('Every 2 days'),
                    value: 'Every 2 days',
                    groupValue: selected,
                    onChanged: (v) => modalSetState(() => selected = v ?? 'Every 2 days'),
                  ),
                  RadioListTile<String>(
                    title: Text('Weekly'),
                    value: 'Weekly',
                    groupValue: selected,
                    onChanged: (v) => modalSetState(() => selected = v ?? 'Weekly'),
                  ),
                  RadioListTile<String>(
                    title: Text('Off'),
                    value: 'Off',
                    groupValue: selected,
                    onChanged: (v) => modalSetState(() => selected = v ?? 'Off'),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Pump Duration',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: _durationOptions.map((secs) {
                      final isSelected = selectedDuration == secs;
                      return ChoiceChip(
                        label: Text('${secs}s'),
                        selected: isSelected,
                        selectedColor: Colors.green[100],
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.green[800] : Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => modalSetState(() => selectedDuration = secs),
                      );
                    }).toList(),
                  ),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text('Cancel'),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            final navigator = Navigator.of(context);
                            final messenger = ScaffoldMessenger.of(this.context);
                            final plantId = widget.plant['_id']?.toString();
                            setState(() {
                              scheduleFrequency = selected;
                              autoMode = selected != 'Off';
                              waterDuration = selectedDuration;
                            });
                            navigator.pop();
                            if (plantId == null || plantId.isEmpty) return;
                            try {
                              final payload = <String, dynamic>{
                                'plant_id': plantId,
                                'name': _plantName,
                                'nickname': _plantNickname,
                                'waterInterval': _intervalFromFrequency(selected),
                                'waterDuration': selectedDuration,
                              };
                              await ApiService.updatePlant(payload);
                              _hasChanges = true;
                            } catch (e) {
                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(ApiService.extractErrorMessage(e, fallback: 'Failed to update schedule')),
                                  backgroundColor: Colors.red[600],
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                          child: Text('Save'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> fetchLogs() async {
    final plantId = widget.plant['_id']?.toString();
    if (plantId == null || plantId.isEmpty) {
      if (mounted) {
        setState(() {
          logsError = 'Missing plant ID';
          isLoadingLogs = false;
        });
      }
      return;
    }
    try {
      final waterRes = await ApiService.getWaterLogs(plantId);
      final waterData = waterRes.data['logs'] as List?;
      final soilRes = await ApiService.getSoilLogs(plantId);
      final soilData = soilRes.data['logs'] as List?;
      
      if (mounted) {
        setState(() {
          logsError = '';
          waterLogs = waterData != null
              ? waterData.map((e) => e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)).toList()
              : [];
          soilLogs = soilData != null
              ? soilData.map((e) => e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)).toList()
              : [];

          // Derive lastWatered from the most recent water log if available.
          String computedLastWatered = 'Never';
          if (waterLogs.isNotEmpty) {
            DateTime? latest;
            for (final log in waterLogs) {
              final ts = log['wateredAt'] ?? log['loggedAt'];
              if (ts != null) {
                try {
                  final dt = DateTime.parse(ts.toString());
                  if (latest == null || dt.isAfter(latest)) latest = dt;
                } catch (_) {
                  // ignore parse errors
                }
              }
            }
            if (latest != null) {
              computedLastWatered = _formatTimeAgo(latest);
            }
          }

          lastWatered = computedLastWatered;

          // Derive soilMoisture from the most recent soil log if available.
          int computedSoilMoisture = soilMoisture;
          if (soilLogs.isNotEmpty) {
            DateTime? latestSoilTime;
            int? latestSoilValue;
            for (final log in soilLogs) {
              final ts = log['loggedAt'] ?? log['measuredAt'] ?? log['timestamp'];
              final val = log['soil_moisture'] ?? log['moisture'] ?? log['value'];
              DateTime? dt;
              if (ts != null) {
                try {
                  dt = DateTime.parse(ts.toString());
                } catch (_) {
                  // ignore parse errors
                }
              }
              if (dt != null) {
                if (latestSoilTime == null || dt.isAfter(latestSoilTime)) {
                  latestSoilTime = dt;
                  if (val != null) {
                    try {
                      latestSoilValue = (val is num) ? val.toInt() : int.parse(val.toString());
                    } catch (_) {
                      // ignore parse errors
                    }
                  }
                }
              } else {
                // If timestamp missing, still consider the value if we don't have any other
                if (latestSoilValue == null && val != null) {
                  try {
                    latestSoilValue = (val is num) ? val.toInt() : int.parse(val.toString());
                  } catch (_) {}
                }
              }
            }
            if (latestSoilValue != null) {
              computedSoilMoisture = latestSoilValue.clamp(0, 100);
            }
          }

          soilMoisture = computedSoilMoisture;
          // Animate moisture gauge from 0 up to the computed value.
          try {
            _moistureController.reset();
            _moistureController.forward();
          } catch (_) {}
          isLoadingLogs = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          logsError = ApiService.extractErrorMessage(e, fallback: 'Error loading logs');
          isLoadingLogs = false;
        });
      }
    }
  }

  void _showPlantSettingsSheet() {
    final nameController = TextEditingController(text: _plantName);
    final nicknameController = TextEditingController(text: _plantNickname);
    String sheetError = '';
    bool isSaving = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, modalSetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Plant Settings',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 20),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Plant Name',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  SizedBox(height: 12),
                  TextField(
                    controller: nicknameController,
                    decoration: InputDecoration(
                      labelText: 'Nickname',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  if (sheetError.isNotEmpty) ...[
                    SizedBox(height: 12),
                    Text(
                      sheetError,
                      style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.w500),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            final newName = nameController.text.trim();
                            final newNickname = nicknameController.text.trim();
                            if (newName.isEmpty || newNickname.isEmpty) {
                              modalSetState(() => sheetError = 'Name and nickname are required');
                              return;
                            }
                            modalSetState(() {
                              isSaving = true;
                              sheetError = '';
                            });
                            try {
                              await ApiService.updatePlant({
                                'plant_id': widget.plant['_id'],
                                'name': newName,
                                'nickname': newNickname,
                                'waterInterval': _intervalFromFrequency(scheduleFrequency),
                                if (widget.plant['waterDuration'] != null)
                                  'waterDuration': widget.plant['waterDuration'],
                              });
                              if (!mounted) return;
                              setState(() {
                                _plantName = newName;
                                _plantNickname = newNickname;
                                _hasChanges = true;
                              });
                              Navigator.of(sheetContext).pop();
                            } catch (e) {
                              modalSetState(() {
                                sheetError = ApiService.extractErrorMessage(e, fallback: 'Failed to update plant');
                                isSaving = false;
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[600],
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('Save Changes'),
                  ),
                  SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: isSaving
                        ? null
                        : () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: Text('Delete Plant'),
                                content: Text('Remove "$_plantNickname" from your plants?'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: Text('Cancel'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red[600],
                                      foregroundColor: Colors.white,
                                    ),
                                    child: Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true) return;
                            modalSetState(() => isSaving = true);
                            try {
                              await ApiService.deletePlant({'plant_id': widget.plant['_id']});
                              if (!mounted) return;
                              Navigator.of(sheetContext).pop();
                              Navigator.of(this.context).pop(true);
                            } catch (e) {
                              modalSetState(() {
                                sheetError = ApiService.extractErrorMessage(e, fallback: 'Failed to delete plant');
                                isSaving = false;
                              });
                            }
                          },
                    icon: Icon(Icons.delete_outline, color: Colors.red[600]),
                    label: Text('Delete Plant', style: TextStyle(color: Colors.red[600])),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.red[200]!),
                      padding: EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      nicknameController.dispose();
    });
  }

  void _showLogsHistorySheet({required bool isWater}) {
    final plantId = widget.plant['_id']?.toString();
    if (plantId == null || plantId.isEmpty) return;
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LogsHistorySheet(
        plantId: plantId,
        isWater: isWater,
        initialLogs: isWater ? waterLogs : soilLogs,
        formatDateTime: _formatDateTime,
      ),
    );
  }

  Color _getStatusColor() {
    if (soilMoisture >= 70) return Colors.green;
    if (soilMoisture >= 40) return Colors.orange;
    return Colors.red;
  }

  String _getStatusText() {
    if (soilMoisture >= 70) return 'Healthy';
    if (soilMoisture >= 40) return 'Needs Attention';
    return 'Critical';
  }

  Widget _buildAnimatedCard({
    required Widget child,
    required int index,
    double? height,
  }) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 600 + (index * 150)),
      tween: Tween(begin: 0.0, end: 1.0),
      curve: Curves.easeOutBack,
      builder: (context, value, _) {
        final double t = value.clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, 30 * (1 - t)),
          child: Opacity(
            opacity: t,
            child: Container(
              height: height,
              margin: EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: RefreshIndicator(
        onRefresh: () => Future.wait([fetchLogs(), _fetchPotStatus()]),
        color: Colors.green[600],
        child: CustomScrollView(
          slivers: [
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            elevation: 0,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            iconTheme: IconThemeData(color: Colors.green[800]),
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios_rounded),
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.pop(context, _hasChanges);
              },
            ),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                _plantNickname,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.green[800],
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
              titlePadding: EdgeInsets.only(left: 60, right: 72, bottom: 16),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      Colors.green[50]!,
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              Container(
                margin: EdgeInsets.only(right: 16),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(Icons.settings_rounded, color: Colors.green[700]),
                  tooltip: 'Settings',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _showPlantSettingsSheet();
                  },
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Overview Card
                  _buildAnimatedCard(
                    index: 0,
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              // Moisture Gauge
                              AnimatedBuilder(
                                animation: _moistureAnimation,
                                builder: (context, child) {
                                  return CustomPaint(
                                    size: Size(100, 100),
                                    painter: _MoisturePainter(
                                      soilMoisture, 
                                      _moistureAnimation.value,
                                    ),
                                    child: Container(
                                      width: 100,
                                      height: 100,
                                      alignment: Alignment.center,
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.eco_rounded,
                                            color: _getStatusColor(),
                                            size: 28,
                                          ),
                                          Text(
                                            '${(soilMoisture * _moistureAnimation.value).round()}%',
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.grey[800],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                              SizedBox(width: 24),
                              // Plant Info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _plantName,
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey[800],
                                      ),
                                    ),
                                    SizedBox(height: 8),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _getStatusColor().withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.check_circle_rounded,
                                            size: 16,
                                            color: _getStatusColor(),
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            _getStatusText(),
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: _getStatusColor(),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.water_drop_rounded,
                                          color: Colors.blue[400],
                                          size: 18,
                                        ),
                                        SizedBox(width: 6),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Last watered',
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              lastWatered,
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey[600],
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 16),
                          Divider(height: 1, color: Colors.grey[200]),
                          SizedBox(height: 12),
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isPotConnected ? Colors.green[50] : Colors.grey[100],
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isPotConnected ? Colors.green[200]! : Colors.grey[300]!,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: isPotConnected ? Colors.green[600] : Colors.grey[500],
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      isLoadingPotStatus && potLastSeenAt == null
                                          ? 'Checking pot...'
                                          : (isPotConnected ? 'Pot Connected' : 'Pot Offline'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isPotConnected ? Colors.green[800] : Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  potLastSeenAt != null
                                      ? 'Last seen ${_formatTimeAgo(potLastSeenAt!)}'
                                      : 'Never connected',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => showPotSetupGuide(context),
                                icon: Icon(Icons.help_outline_rounded, size: 16),
                                label: Text('Setup'),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.green[700],
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Controls Card
                  _buildAnimatedCard(
                    index: 1,
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Plant Controls',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey[800],
                            ),
                          ),
                          SizedBox(height: 20),
                          Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: autoMode 
                                            ? Colors.green[100] 
                                            : Colors.grey[200],
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.auto_mode_rounded,
                                        color: autoMode 
                                            ? Colors.green[700] 
                                            : Colors.grey[600],
                                        size: 20,
                                      ),
                                    ),
                                    SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Auto Watering',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey[800],
                                          ),
                                        ),
                                        Text(
                                          autoMode ? 'Active' : 'Inactive',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Switch(
                                  value: autoMode,
                                  activeColor: Colors.green[600],
                                  onChanged: (val) async {
                                    HapticFeedback.lightImpact();
                                    final newFreq = val
                                        ? (scheduleFrequency == 'Off' ? 'Daily' : scheduleFrequency)
                                        : 'Off';
                                    setState(() {
                                      autoMode = val;
                                      scheduleFrequency = newFreq;
                                    });
                                    final plantId = widget.plant['_id']?.toString();
                                    if (plantId == null || plantId.isEmpty) return;
                                    try {
                                      await ApiService.updatePlant({
                                        'plant_id': plantId,
                                        'name': _plantName,
                                        'nickname': _plantNickname,
                                        'waterInterval': _intervalFromFrequency(newFreq),
                                        'waterDuration': waterDuration,
                                      });
                                      _hasChanges = true;
                                    } catch (e) {
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(ApiService.extractErrorMessage(e, fallback: 'Failed to update auto watering')),
                                          backgroundColor: Colors.red[600],
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  constraints: BoxConstraints(minHeight: 54),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: isPotConnected
                                          ? [Colors.blue[400]!, Colors.blue[600]!]
                                          : [Colors.grey[400]!, Colors.grey[500]!],
                                    ),
                                    borderRadius: BorderRadius.circular(15),
                                    boxShadow: isPotConnected
                                        ? [
                                            BoxShadow(
                                              color: Colors.blue[200]!.withOpacity(0.5),
                                              blurRadius: 8,
                                              offset: Offset(0, 4),
                                            ),
                                          ]
                                        : [],
                                  ),
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                    ),
                                    onPressed: isWateringNow ? null : _showWaterNowSheet,
                                    icon: isWateringNow
                                        ? SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                            ),
                                          )
                                        : Icon(Icons.water_drop_rounded, color: Colors.white),
                                    label: Text(
                                      isWateringNow ? 'Queuing...' : 'Water Now',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Container(
                                  constraints: BoxConstraints(minHeight: 54),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.green[400]!,
                                        Colors.green[600]!,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(15),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.green[200]!.withOpacity(0.5),
                                        blurRadius: 8,
                                        offset: Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                    ),
                                    onPressed: () {
                                      HapticFeedback.mediumImpact();
                                      _showScheduleSheet();
                                    },
                                    icon: Icon(Icons.schedule_rounded, color: Colors.white),
                                    label: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Schedule',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          scheduleFrequency == 'Off'
                                              ? 'Off'
                                              : '$scheduleFrequency · ${waterDuration}s',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Water Logs Card
                  _buildAnimatedCard(
                    index: 2,
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.blue[50],
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.water_drop_rounded,
                                  color: Colors.blue[600],
                                  size: 20,
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Water Activity',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[800],
                                  ),
                                ),
                              ),
                              if (waterLogs.isNotEmpty)
                                TextButton(
                                  onPressed: () => _showLogsHistorySheet(isWater: true),
                                  child: Text(
                                    'View all',
                                    style: TextStyle(
                                      color: Colors.blue[600],
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 20),
                          if (isLoadingLogs)
                            Container(
                              height: 100,
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.green[600]!),
                                ),
                              ),
                            )
                          else if (logsError.isNotEmpty)
                            Container(
                              padding: EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.red[200]!),
                              ),
                              child: Text(
                                logsError,
                                style: TextStyle(color: Colors.red[700]),
                              ),
                            )
                          else if (waterLogs.isEmpty)
                            Container(
                              padding: EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, color: Colors.grey[600]),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'No watering records yet',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...waterLogs.take(3).map((log) => Container(
                              margin: EdgeInsets.only(bottom: 12),
                              padding: EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.blue[100],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.water_drop_rounded,
                                      color: Colors.blue[600],
                                      size: 20,
                                    ),
                                  ),
                                  SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${log['water'] ?? 0} ml',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey[800],
                                          ),
                                        ),
                                        Text(
                                          _formatDateTime(log['wateredAt'] ?? log['loggedAt']),
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )).toList(),
                        ],
                      ),
                    ),
                  ),

                  // Soil Moisture Logs Card
                  _buildAnimatedCard(
                    index: 3,
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.green[50],
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.eco_rounded,
                                  color: Colors.green[600],
                                  size: 20,
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Soil Monitoring',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[800],
                                  ),
                                ),
                              ),
                              if (soilLogs.isNotEmpty)
                                TextButton(
                                  onPressed: () => _showLogsHistorySheet(isWater: false),
                                  child: Text(
                                    'View all',
                                    style: TextStyle(
                                      color: Colors.green[700],
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 20),
                          if (isLoadingLogs)
                            Container(
                              height: 100,
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.green[600]!),
                                ),
                              ),
                            )
                          else if (logsError.isNotEmpty)
                            Container(
                              padding: EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.red[200]!),
                              ),
                              child: Text(
                                logsError,
                                style: TextStyle(color: Colors.red[700]),
                              ),
                            )
                          else if (soilLogs.isEmpty)
                            Container(
                              padding: EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, color: Colors.grey[600]),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'No soil data available yet',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...soilLogs.take(3).map((log) => Container(
                              margin: EdgeInsets.only(bottom: 12),
                              padding: EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.green[50],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.green[100],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.eco_rounded,
                                      color: Colors.green[600],
                                      size: 20,
                                    ),
                                  ),
                                  SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${log['soil_moisture'] ?? 0}% moisture',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey[800],
                                          ),
                                        ),
                                        Text(
                                          _formatDateTime(log['loggedAt']),
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )).toList(),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
  }
}

class _MoisturePainter extends CustomPainter {
  final int moisture;
  final double animationValue;
  
  _MoisturePainter(this.moisture, this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = 8.0;
    final radius = (size.width - strokeWidth) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    
    // Background circle
    final backgroundPaint = Paint()
      ..color = Colors.grey[200]!
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    
    canvas.drawCircle(center, radius, backgroundPaint);
    
    // Animated progress arc
    Color progressColor = Colors.green;
    if (moisture < 40) progressColor = Colors.red;
    else if (moisture < 70) progressColor = Colors.orange;
    
    final foregroundPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    
    double sweepAngle = 2 * pi * (moisture / 100) * animationValue;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      sweepAngle,
      false,
      foregroundPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _LogsHistorySheet extends StatefulWidget {
  final String plantId;
  final bool isWater;
  final List<Map<String, dynamic>> initialLogs;
  final String Function(dynamic) formatDateTime;

  const _LogsHistorySheet({
    required this.plantId,
    required this.isWater,
    required this.initialLogs,
    required this.formatDateTime,
  });

  @override
  State<_LogsHistorySheet> createState() => _LogsHistorySheetState();
}

class _LogsHistorySheetState extends State<_LogsHistorySheet> {
  static const int _pageSize = 10;
  late List<Map<String, dynamic>> _logs;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _logs = List<Map<String, dynamic>>.from(widget.initialLogs);
    _hasMore = _logs.length >= _pageSize;
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() {
      _isLoadingMore = true;
      _error = '';
    });
    try {
      final resp = widget.isWater
          ? await ApiService.getWaterLogs(widget.plantId, skip: _logs.length, limit: _pageSize)
          : await ApiService.getSoilLogs(widget.plantId, skip: _logs.length, limit: _pageSize);
      final raw = resp.data['logs'] as List?;
      final page = raw != null
          ? raw.map((e) => e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _logs.addAll(page);
        _hasMore = page.length >= _pageSize;
        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiService.extractErrorMessage(e, fallback: 'Failed to load more logs');
        _isLoadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accentColor = widget.isWater ? Colors.blue : Colors.green;
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          widget.isWater ? Icons.water_drop_rounded : Icons.eco_rounded,
                          color: accentColor[600],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.isWater ? 'Water Activity History' : 'Soil Monitoring History',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _logs.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _logs.length) {
                      if (_error.isNotEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            children: [
                              Text(_error, style: TextStyle(color: Colors.red[700])),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: _loadMore,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        );
                      }
                      if (_isLoadingMore) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (_hasMore) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: OutlinedButton(
                            onPressed: _loadMore,
                            child: const Text('Load more'),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: Text(
                            'No more records',
                            style: TextStyle(color: Colors.grey[500], fontSize: 13),
                          ),
                        ),
                      );
                    }

                    final log = _logs[index];
                    final title = widget.isWater
                        ? '${log['water'] ?? 0} ml'
                        : '${log['soil_moisture'] ?? 0}% moisture';
                    final ts = widget.isWater
                        ? (log['wateredAt'] ?? log['loggedAt'])
                        : log['loggedAt'];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: accentColor[50],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: accentColor[100],
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.isWater ? Icons.water_drop_rounded : Icons.eco_rounded,
                              color: accentColor[600],
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[800],
                                  ),
                                ),
                                Text(
                                  widget.formatDateTime(ts),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}