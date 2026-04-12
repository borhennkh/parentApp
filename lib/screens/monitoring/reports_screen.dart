import 'package:flutter/material.dart';

import '../../services/monitoring_service.dart';

class ReportsScreen extends StatefulWidget {
  final String parentId;

  const ReportsScreen({super.key, required this.parentId});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _svc = MonitoringService();
  List<DjangoDevice> _devices = [];
  DjangoDevice? _selected;
  int _days = 7;
  DailyReportsPayload? _daily;
  BlockedAttemptsPayload? _attempts;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final list = await _svc.fetchDevices(widget.parentId);
    if (!mounted) return;
    setState(() {
      _devices = list;
      _selected = list.isEmpty ? null : list.first;
    });
    await _refresh();
  }

  Future<void> _refresh() async {
    final dev = _selected;
    if (dev == null) {
      setState(() {
        _daily = null;
        _attempts = null;
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    final d = await _svc.fetchDailyReports(dev.deviceId, days: _days);
    final a = await _svc.fetchBlockedAttempts(dev.deviceId, days: _days);
    if (!mounted) return;
    setState(() {
      _daily = d;
      _attempts = a;
      _loading = false;
    });
  }

  String _fmtMs(int ms) {
    if (ms <= 0) return '0m';
    final m = ms ~/ 60000;
    final h = m ~/ 60;
    final rm = m % 60;
    if (h > 0) return '${h}h ${rm}m';
    return '${rm}m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5FA),
      appBar: AppBar(
        title: const Text('Reports'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2D1B69),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _refresh,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_devices.isEmpty)
            Text(
              'No devices in Django yet. Pair the child app and start the monitoring server.',
              style: TextStyle(color: Colors.grey.shade700),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<DjangoDevice>(
                          isExpanded: true,
                          value: _selected,
                          items: _devices
                              .map(
                                (d) => DropdownMenuItem(
                                  value: d,
                                  child: Text(
                                    d.childName?.isNotEmpty == true
                                        ? d.childName!
                                        : d.deviceId.substring(0, 8),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (d) async {
                            if (d == null) return;
                            setState(() => _selected = d);
                            await _refresh();
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _days,
                        items: const [
                          DropdownMenuItem(value: 7, child: Text('7 days')),
                          DropdownMenuItem(value: 14, child: Text('14 days')),
                          DropdownMenuItem(value: 30, child: Text('30 days')),
                        ],
                        onChanged: (v) async {
                          if (v == null) return;
                          setState(() => _days = v);
                          await _refresh();
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
          else if (_selected != null) ...[
            const Text(
              'Daily screen time',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: Color(0xFF2D1B69),
              ),
            ),
            const SizedBox(height: 8),
            if (_daily == null || _daily!.reports.isEmpty)
              Text('No usage reports yet.', style: TextStyle(color: Colors.grey.shade600))
            else
              ..._daily!.reports.map(
                (r) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              r.date,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              _fmtMs(r.totalScreenTime),
                              style: const TextStyle(color: Color(0xFF7A5AF8)),
                            ),
                          ],
                        ),
                        if (r.blockedAttempts > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${r.blockedAttempts} blocked open attempts',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            ),
                          ),
                        if (r.mostUsedApps.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          const Text('Top apps', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                          ...r.mostUsedApps.take(5).map(
                                (a) => Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(child: Text('${a['name']}', overflow: TextOverflow.ellipsis)),
                                      Text(_fmtMs((a['time'] as num?)?.toInt() ?? 0)),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            const Text(
              'Blocked attempts',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: Color(0xFF2D1B69),
              ),
            ),
            const SizedBox(height: 8),
            if (_attempts == null || _attempts!.attempts.isEmpty)
              Text('No blocked attempts recorded.', style: TextStyle(color: Colors.grey.shade600))
            else
              ..._attempts!.attempts.take(40).map(
                    (a) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(a.appName),
                      subtitle: Text(
                        DateTime.fromMillisecondsSinceEpoch(a.timestamp).toLocal().toString(),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
          ],
        ],
      ),
    );
  }
}
