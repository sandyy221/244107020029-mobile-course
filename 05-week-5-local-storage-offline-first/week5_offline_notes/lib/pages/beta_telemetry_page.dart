import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/monitoring_service.dart';

/// Halaman diagnostik & verifikasi telemetry rilis beta (Week 14).
///
/// Memungkinkan tester internal memicu event Analytics non-sensitif
/// (`beta_feedback_sent`) serta error non-fatal uji untuk Crashlytics,
/// dan meninjau bahwa tidak ada data pribadi/rahasia yang keluar dari aplikasi.
class BetaTelemetryPage extends ConsumerStatefulWidget {
  const BetaTelemetryPage({super.key});

  @override
  ConsumerState<BetaTelemetryPage> createState() => _BetaTelemetryPageState();
}

class _BetaTelemetryPageState extends ConsumerState<BetaTelemetryPage> {
  String _selectedCategory = 'general';

  static const _categories = <String, String>{
    'general': 'Umum',
    'ui_ux': 'Tampilan & UX',
    'performance': 'Performa',
    'sync': 'Sinkronisasi',
  };

  Future<void> _sendBetaFeedbackEvent() async {
    final monitoring = ref.read(monitoringServiceProvider);
    await monitoring.logBetaFeedbackSent(
      screenName: 'home',
      category: _selectedCategory,
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Event beta_feedback_sent ($_selectedCategory) tercatat '
          '(${monitoring.isFirebaseActive ? 'Firebase' : 'Fallback Lokal'}).',
        ),
      ),
    );
  }

  Future<void> _sendNonFatalTestError() async {
    final monitoring = ref.read(monitoringServiceProvider);
    await monitoring.recordNonFatalError(
      StateError('Simulasi non-fatal error uji beta Week 14'),
      StackTrace.current,
      reason: 'Verifikasi jalur laporan non-fatal Crashlytics (build uji)',
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Laporan non-fatal error uji tercatat '
          '(${monitoring.isFirebaseActive ? 'Firebase Crashlytics' : 'Fallback Lokal'}).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monitoring = ref.watch(monitoringServiceProvider);
    final records = monitoring.records;

    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostik & Beta Telemetry')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status Kandidat Rilis',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.verified_outlined, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Versi Build: ${monitoring.appVersion}',
                        key: const Key('beta-version-text'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        monitoring.isFirebaseActive
                            ? Icons.cloud_done_outlined
                            : Icons.developer_mode_outlined,
                        size: 18,
                        color: monitoring.isFirebaseActive
                            ? Colors.green
                            : Colors.orange,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          monitoring.isFirebaseActive
                              ? 'Telemetry: Firebase Aktif'
                              : 'Telemetry: Mode Fallback Lokal (Firebase belum dikonfigurasi)',
                          key: const Key('telemetry-mode-text'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Catatan privasi: Seluruh parameter disanitasi oleh '
                    'LogSanitizer. Email, token, API key, dan isi catatan '
                    'tidak pernah dikirim ke Analytics/Crashlytics.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1. Uji Event Analytics Non-Sensitif',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: _categories.entries.map((entry) {
                      return ChoiceChip(
                        label: Text(entry.value),
                        selected: _selectedCategory == entry.key,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _selectedCategory = entry.key);
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('send-beta-feedback-btn'),
                    onPressed: _sendBetaFeedbackEvent,
                    icon: const Icon(Icons.analytics_outlined),
                    label: const Text('Kirim Event beta_feedback_sent'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '2. Uji Non-Fatal Error (Crashlytics)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Mengirim satu error non-fatal buatan tanpa menutup aplikasi. '
                    'Uji crash fatal hanya dilakukan pada perangkat uji resmi.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('send-non-fatal-error-btn'),
                    onPressed: _sendNonFatalTestError,
                    icon: const Icon(Icons.bug_report_outlined),
                    label: const Text('Kirim Non-Fatal Error Uji'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Riwayat Telemetry Sesi Ini (${records.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (records.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Belum ada event atau error uji tercatat pada sesi ini.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            ...records.map(
              (record) => Card(
                child: ListTile(
                  leading: Icon(
                    record.type == TelemetryRecordType.analyticsEvent
                        ? Icons.bar_chart_outlined
                        : Icons.warning_amber_outlined,
                    color: record.type == TelemetryRecordType.analyticsEvent
                        ? Colors.blue
                        : Colors.deepOrange,
                  ),
                  title: Text(record.name),
                  subtitle: Text(
                    record.type == TelemetryRecordType.analyticsEvent
                        ? 'Params: ${record.parameters} • '
                              '${record.deliveredToFirebase ? 'Firebase' : 'Lokal'}'
                        : 'Reason: ${record.reason ?? '-'} • '
                              '${record.deliveredToFirebase ? 'Firebase' : 'Lokal'}',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
