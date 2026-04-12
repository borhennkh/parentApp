import 'package:flutter/material.dart';

import '../../services/monitoring_service.dart';

/// Blocks / unblocks packages on a child device via Django commands.
class AppBlockingScreen extends StatefulWidget {
  final String parentId;

  const AppBlockingScreen({super.key, required this.parentId});

  @override
  State<AppBlockingScreen> createState() => _AppBlockingScreenState();
}

class _AppBlockingScreenState extends State<AppBlockingScreen> {
  final _svc = MonitoringService();
  List<DjangoDevice> _devices = [];
  DjangoDevice? _selected;
  Set<String> _blockedPackages = {};
  bool _loading = true;
  String? _error;

  static const _catalog = <MapEntry<String, String>>[
    MapEntry('com.google.android.youtube', 'YouTube'),
    MapEntry('com.instagram.android', 'Instagram'),
    MapEntry('com.zhiliaoapp.musically', 'TikTok'),
    MapEntry('com.facebook.katana', 'Facebook'),
    MapEntry('com.snapchat.android', 'Snapchat'),
    MapEntry('com.twitter.android', 'X (Twitter)'),
    MapEntry('com.android.chrome', 'Chrome'),
    MapEntry('org.telegram.messenger', 'Telegram'),
    MapEntry('com.whatsapp', 'WhatsApp'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final list = await _svc.fetchDevices(widget.parentId);
    if (!mounted) return;
    if (list.isEmpty) {
      setState(() {
        _devices = [];
        _selected = null;
        _blockedPackages = {};
        _loading = false;
        _error = 'No devices registered yet. Pair the child app and ensure Django is running.';
      });
      return;
    }
    DjangoDevice sel;
    if (_selected != null) {
      final match = list.where((d) => d.deviceId == _selected!.deviceId);
      sel = match.isEmpty ? list.first : match.first;
    } else {
      sel = list.first;
    }
    final blocked = await _svc.fetchBlockedApps(sel.deviceId);
    if (!mounted) return;
    setState(() {
      _devices = list;
      _selected = sel;
      _blockedPackages = blocked.map((e) => e.packageName).toSet();
      _loading = false;
    });
  }

  Future<void> _onToggle(String packageName, String appName, bool shouldBlock) async {
    final dev = _selected;
    if (dev == null) return;
    final ok = await _svc.createCommand(
      deviceId: dev.deviceId,
      type: shouldBlock ? 'BLOCK' : 'UNBLOCK',
      packageName: packageName,
      appName: appName,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send command. Is Django running?')),
      );
      return;
    }
    setState(() {
      if (shouldBlock) {
        _blockedPackages.add(packageName);
      } else {
        _blockedPackages.remove(packageName);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(shouldBlock ? 'Block queued for $appName' : 'Unblock queued for $appName')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5FA),
      appBar: AppBar(
        title: const Text('App blocking'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2D1B69),
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        _error!,
                        style: TextStyle(color: Colors.red.shade700, fontSize: 14),
                      ),
                    ),
                  if (_devices.isNotEmpty) ...[
                    const Text(
                      'Child device',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF2D1B69),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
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
                                          ? '${d.childName} (${d.isOnline ? "online" : "offline"})'
                                          : '${d.deviceId.substring(0, 8)}… (${d.isOnline ? "online" : "offline"})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (d) async {
                              if (d == null) return;
                              setState(() => _selected = d);
                              final blocked = await _svc.fetchBlockedApps(d.deviceId);
                              if (mounted) {
                                setState(() {
                                  _blockedPackages = blocked.map((e) => e.packageName).toSet();
                                });
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  const Text(
                    'Common apps',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: Color(0xFF2D1B69),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._catalog.map(
                    (e) {
                      final blocked = _blockedPackages.contains(e.key);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: SwitchListTile(
                          title: Text(e.value),
                          subtitle: Text(e.key, style: const TextStyle(fontSize: 11)),
                          value: blocked,
                          activeThumbColor: const Color(0xFF7A5AF8),
                          activeTrackColor: const Color(0xFF7A5AF8).withValues(alpha: 0.35),
                          onChanged: _selected == null
                              ? null
                              : (v) => _onToggle(e.key, e.value, v),
                        ),
                      );
                    },
                  ),
                ],
              ),
      ),
    );
  }
}
