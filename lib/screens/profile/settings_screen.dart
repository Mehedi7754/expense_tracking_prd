import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/services/cache_retention_service.dart';
import '../../core/widgets/notification_banner.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final config = ref.watch(companyConfigProvider);
    final user = ref.watch(authProvider).currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAdmin = user?.role.isAdminOrFinance ?? false;
    final defaultBenefitPct =
        (config.isLoadedFromServer
                ? config.defaultOfficeBenefitRate
                : settings.defaultOfficeBenefitRate) *
            100;
    final warnPct = (config.receiptWarningThreshold * 100).round();
    final redFlagPct = (config.receiptRedFlagThreshold * 100).round();
    final criticalPct = (config.receiptCriticalThreshold * 100).round();
    final foodAllowance =
        config.isLoadedFromServer
            ? config.dailyFoodAllowance
            : settings.dailyFoodAllowance;
    final rawRates = config.rawSettings['assignment_benefit_rates'];
    final assignmentRates = rawRates is Map ? rawRates : const {};
    String rateLabel(String key, double fallbackPct) {
      final v = assignmentRates[key];
      if (v is num) {
        final pct = v <= 1 ? v * 100 : v.toDouble();
        return '${pct.toStringAsFixed(0)}%';
      }
      return '${fallbackPct.toStringAsFixed(0)}%';
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        title: const Text('GW Project Settings & Rules'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            // Currency
            Text('Currency & Regional Formats', style: AppTextStyles.titleSmall),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.currency_exchange_rounded, size: 20, color: AppColors.getPrimary(context)),
                      const SizedBox(width: 10),
                      Text('Preferred Display Currency', style: AppTextStyles.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Default currency is Bangladeshi Taka (৳). Formats in Lakhs (L) and Crores (Cr).',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: settings.preferredCurrency,
                    items: AppConstants.supportedCurrencies.map((curr) {
                      final symbol = AppConstants.currencySymbols[curr] ?? '';
                      return DropdownMenuItem<String>(value: curr, child: Text('$curr ($symbol)'));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        ref.read(settingsProvider.notifier).setCurrency(val);
                        NotificationBanner.showSuccess(context, 'Preferred currency set to $val.');
                      }
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // PRD Section 9: Configurable Office Benefit (30%)
            if (isAdmin) ...[
              Text('Office Benefit Configuration (PRD Section 9)', style: AppTextStyles.titleSmall),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Fixed percentage applied automatically to Direct Project Costs without manual entry.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Default Office Benefit Rate:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        Text('${defaultBenefitPct.toStringAsFixed(0)}%',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.getPrimary(context))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('By Assignment Type:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    _buildRateRow('Direct Consultancy', rateLabel('direct_consultancy', defaultBenefitPct)),
                    _buildRateRow('Government', rateLabel('government', defaultBenefitPct)),
                    _buildRateRow('Private', rateLabel('private', defaultBenefitPct)),
                    _buildRateRow('Sub-consultancy', rateLabel('sub_consultancy', defaultBenefitPct)),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // PRD Section 11 & 12: Configurable Receipt Compliance Thresholds
              Text('Receipt Compliance Thresholds (PRD Section 11 & 12)', style: AppTextStyles.titleSmall),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Dual indicator thresholds governing automated compliance flags and justification triggers.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    _buildThresholdItem(Icons.check_circle_rounded, 'Normal Threshold', 'Below $warnPct%', AppColors.success),
                    const Divider(height: 16),
                    _buildThresholdItem(Icons.info_outline_rounded, 'Warning Threshold', '$warnPct% – $redFlagPct%', AppColors.warning),
                    const Divider(height: 16),
                    _buildThresholdItem(Icons.warning_amber_rounded, 'Red Flag / High Risk Threshold', 'Above $redFlagPct% (Justification Required)', AppColors.error),
                    const Divider(height: 16),
                    _buildThresholdItem(Icons.error_outline_rounded, 'Critical Risk Threshold', 'Above $criticalPct%', const Color(0xFF991B1B)),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // PRD Section 6: Food Allowance Limit
              Text('Daily Food Allowance Limit (PRD Section 6)', style: AppTextStyles.titleSmall),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Per Person Daily Limit:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          Text('Flags unusually high claims automatically', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('${config.currencySymbol} ${foodAllowance.toInt()}',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.getPrimary(context))),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Project Cost Tax Configuration
              Text('Project Cost Tax Rates Configuration', style: AppTextStyles.titleSmall),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Available Tax / VAT Rates', style: AppTextStyles.labelMedium),
                              const SizedBox(height: 4),
                              Text(
                                'Configure quick selectable tax rates for project expenses.',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          icon: const Icon(Icons.add_rounded, size: 20),
                          tooltip: 'Add Tax Rate',
                          onPressed: () => _showAddTaxRateDialog(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: settings.availableTaxRates.map((rate) {
                        final isZero = rate == 0.0;
                        return Chip(
                          label: Text(
                            isZero ? '0% (No Tax)' : '${rate.toStringAsFixed(rate.truncateToDouble() == rate ? 0 : 1)}%',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          deleteIcon: isZero ? null : const Icon(Icons.close_rounded, size: 16),
                          onDeleted: isZero
                              ? null
                              : () {
                                  ref.read(settingsProvider.notifier).removeTaxRate(rate);
                                  NotificationBanner.showSuccess(context, 'Removed ${rate.toStringAsFixed(1)}% tax rate.');
                                },
                          backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                          side: BorderSide(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Appearance Theme
            Text('Interface Theme', style: AppTextStyles.titleSmall),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Dark Mode', style: AppTextStyles.labelMedium),
                subtitle: Text('Switch between light executive and dark OLED themes.', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                value: settings.isDarkMode,
                onChanged: (val) => ref.read(settingsProvider.notifier).toggleTheme(val),
              ),
            ),

            const SizedBox(height: 24),

            // Document Retention & Storage Cleanup
            Text('Storage & Document Retention', style: AppTextStyles.titleSmall),
            const SizedBox(height: 8),
            const _StorageRetentionCard(),
            const SizedBox(height: 24),

            // Danger Zone for Super Admin
            if (user?.role == UserRole.mainAdmin) ...[
              Text(
                'Danger Zone — System Purge',
                style: AppTextStyles.titleSmall.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const _DangerZoneCard(),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    ),
  ),
);
  }

  Widget _buildRateRow(String type, String rate) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(type, style: const TextStyle(fontSize: 12))),
          const SizedBox(width: 8),
          Text(rate, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildThresholdItem(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color),
        ),
      ],
    );
  }

  void _showAddTaxRateDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Add Tax Rate', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter the tax/VAT percentage to make available for project expense claims:',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Tax Percentage (%)',
                hintText: 'e.g. 12.0',
                suffixText: '%',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final rate = double.tryParse(controller.text.trim());
              if (rate != null && rate >= 0 && rate <= 100) {
                ref.read(settingsProvider.notifier).addTaxRate(rate);
                Navigator.of(dialogCtx).pop();
                NotificationBanner.showSuccess(context, 'Added ${rate.toStringAsFixed(1)}% to available tax rates.');
              } else {
                NotificationBanner.showError(context, 'Enter a valid rate between 0% and 100%');
              }
            },
            child: const Text('Add Rate'),
          ),
        ],
      ),
    );
  }
}

class _StorageRetentionCard extends StatefulWidget {
  const _StorageRetentionCard();

  @override
  State<_StorageRetentionCard> createState() => _StorageRetentionCardState();
}

class _StorageRetentionCardState extends State<_StorageRetentionCard> {
  int _retentionDays = 30;
  String _cacheSize = 'Calculating...';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadStorageData();
  }

  Future<void> _loadStorageData() async {
    final days = await CacheRetentionService.getRetentionDays();
    final size = await CacheRetentionService.getFormattedCacheSize();
    if (mounted) {
      setState(() {
        _retentionDays = days;
        _cacheSize = size;
      });
    }
  }

  Future<void> _updateRetention(int days) async {
    await CacheRetentionService.setRetentionDays(days);
    setState(() => _retentionDays = days);
    if (mounted) {
      NotificationBanner.showSuccess(
        context,
        'Document retention policy set to ${CacheRetentionService.getRetentionLabel(days)}.',
      );
    }
  }

  Future<void> _clearCache() async {
    setState(() => _isLoading = true);
    final count = await CacheRetentionService.clearAllCache();
    final size = await CacheRetentionService.getFormattedCacheSize();
    if (mounted) {
      setState(() {
        _cacheSize = size;
        _isLoading = false;
      });
      NotificationBanner.showSuccess(context, 'Purged $count cached files. Current cache: $_cacheSize');
    }
  }

  Future<void> _runCleanup() async {
    setState(() => _isLoading = true);
    final count = await CacheRetentionService.cleanupExpiredFiles();
    final size = await CacheRetentionService.getFormattedCacheSize();
    if (mounted) {
      setState(() {
        _cacheSize = size;
        _isLoading = false;
      });
      NotificationBanner.showSuccess(context, 'Cleanup complete: $count expired files removed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cleaning_services_rounded, size: 20, color: AppColors.getPrimary(context)),
              const SizedBox(width: 10),
              Text('Automatic Cache & Export Purge', style: AppTextStyles.labelMedium),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Automatically deletes temporary receipt images, downloaded reports (PDF/Excel/Word), and local cached documents to safeguard device storage.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: _retentionDays,
            decoration: const InputDecoration(
              labelText: 'Retention Schedule',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            items: CacheRetentionService.retentionOptions.map((days) {
              return DropdownMenuItem<int>(
                value: days,
                child: Text(CacheRetentionService.getRetentionLabel(days)),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) {
                _updateRetention(val);
              }
            },
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.storage_rounded, size: 16, color: isDark ? Colors.white70 : const Color(0xFF475569)),
                    const SizedBox(width: 8),
                    Text(
                      'Temporary Cache Size:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : const Color(0xFF475569)),
                    ),
                  ],
                ),
                Text(
                  _cacheSize,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getPrimary(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.auto_delete_outlined, size: 16),
                  label: const Text('Clean Expired', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  onPressed: _isLoading ? null : _runCleanup,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE11D48),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.delete_forever_rounded, size: 16),
                  label: const Text('Clear All Cache', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  onPressed: _isLoading ? null : _clearCache,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DangerZoneCard extends ConsumerStatefulWidget {
  const _DangerZoneCard();

  @override
  ConsumerState<_DangerZoneCard> createState() => _DangerZoneCardState();
}

class _DangerZoneCardState extends ConsumerState<_DangerZoneCard> {
  String _confirmCode = '';
  final _inputController = TextEditingController();
  bool _isWiping = false;
  List<dynamic> _backups = [];
  bool _isLoadingBackups = false;
  String? _revertingId;

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
    final rand = Random();
    final code = List.generate(12, (_) => chars[rand.nextInt(chars.length)]).join();
    setState(() {
      _confirmCode = code;
      _inputController.clear();
    });
  }

  Future<void> _loadBackups() async {
    setState(() => _isLoadingBackups = true);
    try {
      final client = ref.read(apiClientProvider);
      final res = await client.get(ApiEndpoints.dataBackups);
      if (mounted) {
        setState(() {
          _backups = res is List ? res : [];
          _isLoadingBackups = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingBackups = false);
    }
  }

  Future<void> _wipeAllData() async {
    if (_inputController.text.trim() != _confirmCode) return;
    setState(() => _isWiping = true);
    try {
      final client = ref.read(apiClientProvider);
      await client.delete(
        ApiEndpoints.wipeAllData,
        body: {'confirmToken': _confirmCode},
      );
      if (mounted) {
        setState(() {
          _confirmCode = '';
          _inputController.clear();
          _isWiping = false;
        });
        NotificationBanner.showSuccess(
          context,
          'All project data has been permanently deleted. Backup snapshot created.',
        );
        _loadBackups();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isWiping = false);
        NotificationBanner.showError(context, 'Wipe failed: $e');
      }
    }
  }

  Future<void> _revertBackup(String id) async {
    setState(() => _revertingId = id);
    try {
      final client = ref.read(apiClientProvider);
      final res = await client.post(ApiEndpoints.revertBackup(id));
      if (mounted) {
        setState(() => _revertingId = null);
        final msg = res is Map && res['message'] != null
            ? res['message'].toString()
            : 'Backup revert requested.';
        NotificationBanner.showSuccess(context, msg);
        _loadBackups();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _revertingId = null);
        NotificationBanner.showError(context, 'Revert failed: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCodeMatched = _confirmCode.isNotEmpty && _inputController.text.trim() == _confirmCode;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF261014) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDA4AF), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, size: 22, color: Color(0xFFE11D48)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Delete All System Data (Super Admin Only)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isDark ? const Color(0xFFFDA4AF) : const Color(0xFF9F1239),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'This permanently wipes all projects, employee records, expense submissions, attendance tracking, tasks, and notifications. System administrator accounts remain active.',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? const Color(0xFFFECDD3) : const Color(0xFF881337),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          if (_confirmCode.isEmpty) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.delete_forever_rounded, size: 18),
              label: const Text(
                'Initiate Data Wipe',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              onPressed: _generateCode,
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF3B1219) : const Color(0xFFFFE4E6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFB7185)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Type the following 12-character security code to confirm:',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFFFDA4AF) : const Color(0xFF9F1239),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    _confirmCode,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      fontFamily: 'monospace',
                      color: Color(0xFFE11D48),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _inputController,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                fontSize: 14,
                letterSpacing: 2,
              ),
              decoration: InputDecoration(
                hintText: 'Type 12-character code',
                filled: true,
                fillColor: isDark ? AppColors.darkSurface : Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFFB7185)),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  tooltip: 'Paste code',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _confirmCode));
                    _inputController.text = _confirmCode;
                    setState(() {});
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE11D48),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade400,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: _isWiping
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.delete_forever_rounded, size: 18),
                    label: Text(
                      _isWiping ? 'Wiping All Data...' : 'Confirm Delete All',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                    onPressed: isCodeMatched && !_isWiping ? _wipeAllData : null,
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    setState(() {
                      _confirmCode = '';
                      _inputController.clear();
                    });
                  },
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          const Divider(color: Color(0xFFFDA4AF)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Wipe History & Backups',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              IconButton(
                icon: _isLoadingBackups
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
                tooltip: 'Refresh backups',
                onPressed: _isLoadingBackups ? null : _loadBackups,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_backups.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No past wipe history found.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            )
          else
            ..._backups.map((b) {
              final id = b['id']?.toString() ?? '';
              final createdAt = b['createdAt']?.toString() ?? '';
              final rowCounts = b['rowCounts'] as Map<String, dynamic>? ?? {};
              final isReverted = rowCounts['reverted'] == true;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Wipe: $createdAt',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rowCounts.entries
                                .where((e) => e.key != 'reverted')
                                .map((e) => '${e.key}: ${e.value}')
                                .join(' · '),
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (isReverted)
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Reverted',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade800,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: isReverted || _revertingId == id
                          ? null
                          : () => _revertBackup(id),
                      child: _revertingId == id
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 1.5),
                            )
                          : const Text('Revert', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
