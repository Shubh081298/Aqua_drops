import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../app_colors.dart';
import '../../../app_constants.dart';

// ════════════════════════════════════════════════════════════════════════════
// SearchHubSheet
// Owner types the hub's 6-character device code (shown on the hub's setup
// page / box). The app reads claims/{code} → deviceId, shows that one hub,
// and the owner enters name + location → claims it. Firestore rules reject
// a claim without the matching code, so nobody can claim someone else's hub.
// ════════════════════════════════════════════════════════════════════════════

class SearchHubSheet extends StatefulWidget {
  const SearchHubSheet({super.key});

  /// Open as a bottom sheet and await claim result (true = device claimed).
  static Future<bool> show(BuildContext context) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SearchHubSheet(),
    );
    return result ?? false;
  }

  @override
  State<SearchHubSheet> createState() => _SearchHubSheetState();
}

class _SearchHubSheetState extends State<SearchHubSheet> {
  bool _loading = false;
  bool _searched = false;
  String? _error;
  List<Map<String, dynamic>> _hubs = [];
  final _codeCtrl = TextEditingController();

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  /// Upper-case and drop spaces/dashes. Codes never contain 0, 1, I, L or O.
  static String _normalize(String raw) =>
      raw.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

  Future<void> _search() async {
    final code = _normalize(_codeCtrl.text);
    FocusScope.of(context).unfocus();
    if (code.length != 6) {
      setState(() {
        _searched = true; _hubs = [];
        _error = 'The device code has 6 characters.';
      });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final db = FirebaseFirestore.instance;
      // Hub publishes claims/{code} → { deviceId } when it registers.
      final claim = await db.collection('claims').doc(code).get();
      final deviceId = claim.data()?['deviceId'] as String?;
      if (!claim.exists || deviceId == null || deviceId.isEmpty) {
        throw 'No hub found with code $code. Check the code and make sure '
            'the hub is connected to Wi-Fi.';
      }
      final dev = await db.collection(AppConstants.colDevices).doc(deviceId).get();
      final data = dev.data();
      if (!dev.exists || data == null) {
        throw 'This hub has not finished registering. Wait a minute and try again.';
      }
      if ((data['ownerId'] as String? ?? '').isNotEmpty) {
        throw 'This hub is already added to an account.';
      }
      final hub = <String, dynamic>{
        'id':              dev.id,
        'claimCode':       code,
        'hardwareId':      data['hardwareId'] ?? dev.id,
        'deviceName':      data['deviceName'] ?? 'AquaDrops Hub',
        'ipAddress':       data['ipAddress'] ?? '',
        'firmwareVersion': data['firmwareVersion'] ?? '',
        'lastSeen':        data['registeredAt'],
      };
      setState(() { _hubs = [hub]; _loading = false; _searched = true; });
    } on FirebaseException catch (e) {
      setState(() {
        _hubs = []; _loading = false; _searched = true;
        _error = e.code == 'permission-denied'
            ? 'This hub is already added to an account.'
            : (e.message ?? e.code);
      });
    } catch (e) {
      setState(() {
        _hubs = []; _loading = false; _searched = true; _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq     = MediaQuery.of(context);
    final height = mq.size.height * 0.88;

    return Padding(
      // keep the Find button and results above the keyboard
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
      height: height,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(children: [
        // Handle bar
        Container(
          margin: const EdgeInsets.only(top: 12, bottom: 4),
          width: 40, height: 4,
          decoration: BoxDecoration(
            color: const Color(0xFFDDE3EF),
            borderRadius: BorderRadius.circular(2),
          ),
        ),

        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.wifi_find_outlined,
                  color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add Hub',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                        color: AppColors.primary, letterSpacing: -0.4)),
                SizedBox(height: 2),
                Text('Enter the device code shown during hub setup',
                    style: TextStyle(fontSize: 13, color: Color(0xFF4A5D70))),
              ],
            )),
          ]),
        ),

        const Divider(height: 1, color: Color(0xFFEEF2F8)),

        // Help: how to put a new hub on Wi-Fi (hotspot setup)
        const _NewHubHelp(),

        // Device code entry (label above the field, same style as login)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Device code',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                    color: AppColors.primary)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: TextField(
                controller: _codeCtrl,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                maxLength: 7,
                style: const TextStyle(fontSize: 18, letterSpacing: 4,
                    fontFamily: 'monospace', fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: '7KQ2MX',
                  hintStyle: const TextStyle(fontSize: 16, letterSpacing: 4,
                      color: Color(0xFF647586)),
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 15),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                          color: AppColors.secondary, width: 1.5)),
                ),
                onSubmitted: (_) => _search(),
              )),
              const SizedBox(width: 10),
              SizedBox(height: 54, child: FilledButton(
                onPressed: _loading ? null : _search,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Find',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              )),
            ]),
            const SizedBox(height: 6),
            const Text('6 characters, no 0, 1, I, L or O. Shown on the hub\'s setup page.',
                style: TextStyle(fontSize: 12, color: Color(0xFF4A5D70))),
          ]),
        ),

        // Body
        Expanded(child: _buildBody()),
      ]),
    ));
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppColors.primary),
          SizedBox(height: 16),
          Text('Looking up the device code…',
              style: TextStyle(color: AppColors.textSecondary)),
        ],
      ));
    }

    if (_error != null) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.error_outline_rounded,
              size: 48, color: AppColors.critical),
          const SizedBox(height: 12),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.critical, fontSize: 13)),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _search,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary),
          ),
        ]),
      ));
    }

    if (_hubs.isEmpty && !_searched) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'Enter the device code above and tap Find.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.5),
        ),
      );
    }

    if (_hubs.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.search_off_rounded,
                size: 48, color: AppColors.primary),
          ),
          const SizedBox(height: 20),
          const Text('No hub found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          const Text(
            'Check the device code, and make sure the hub is powered on '
            'and connected to Wi-Fi.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _search,
            icon: const Icon(Icons.refresh, color: AppColors.primary),
            label: const Text('Try again',
                style: TextStyle(color: AppColors.primary,
                    fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ]),
      ));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _hubs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) => _HubTile(
        hub: _hubs[i],
        onClaim: () async {
          final claimed = await _ClaimDialog.show(context, _hubs[i]);
          if (claimed && context.mounted) {
            Navigator.pop(context, true);
          }
        },
      ),
    );
  }
}

// ── Hub tile ──────────────────────────────────────────────────────────────────
class _HubTile extends StatelessWidget {
  const _HubTile({required this.hub, required this.onClaim});
  final Map<String, dynamic> hub;
  final VoidCallback onClaim;

  String _formatLastSeen(dynamic ts) {
    if (ts is! Timestamp) return 'Registered recently';
    final dt = ts.toDate();
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1)   return 'Registered just now';
    if (diff.inMinutes < 60)  return 'Registered ${diff.inMinutes}m ago';
    if (diff.inHours < 24)    return 'Registered ${diff.inHours}h ago';
    return 'Registered ${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final hwId     = hub['hardwareId'] as String? ?? '';
    final ip       = hub['ipAddress']  as String? ?? '';
    final fw       = hub['firmwareVersion']  as String? ?? '';
    final lastSeen = _formatLastSeen(hub['lastSeen']);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(color: Color(0x08172B4D),
              blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onClaim,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              // Hub icon
              Container(
                width: 46, height: 46,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.router_outlined,
                    color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 14),

              // Details
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Text('Aqua Drops Hub',
                        style: TextStyle(fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('Ready',
                          style: TextStyle(fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.success)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text(hwId,
                      style: const TextStyle(fontSize: 11,
                          color: AppColors.textSecondary,
                          fontFamily: 'monospace')),
                  const SizedBox(height: 2),
                  Row(children: [
                    const Icon(Icons.access_time_rounded,
                        size: 11, color: AppColors.textSecondary),
                    const SizedBox(width: 3),
                    Text(lastSeen,
                        style: const TextStyle(fontSize: 11,
                            color: AppColors.textSecondary)),
                    if (ip.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      const Icon(Icons.wifi_rounded,
                          size: 11, color: AppColors.textSecondary),
                      const SizedBox(width: 3),
                      Text(ip,
                          style: const TextStyle(fontSize: 11,
                              color: AppColors.textSecondary,
                              fontFamily: 'monospace')),
                    ],
                    if (fw.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Text('v$fw',
                          style: const TextStyle(fontSize: 10,
                              color: AppColors.textSecondary)),
                    ],
                  ]),
                ],
              )),

              // Claim arrow
              Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.link_rounded,
                    color: Colors.white, size: 18),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── Claim dialog ──────────────────────────────────────────────────────────────
class _ClaimDialog extends StatefulWidget {
  const _ClaimDialog({required this.hub});
  final Map<String, dynamic> hub;

  static Future<bool> show(BuildContext context, Map<String, dynamic> hub) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ClaimDialog(hub: hub),
    ) ?? false;
  }

  @override
  State<_ClaimDialog> createState() => _ClaimDialogState();
}

class _ClaimDialogState extends State<_ClaimDialog> {
  final _formKey  = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController(text: 'My Tank');
  final _locCtrl  = TextEditingController();
  bool   _saving  = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locCtrl.dispose();
    super.dispose();
  }

  Future<void> _claim() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _saving = true; _error = null; });

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() { _saving = false; _error = 'Not signed in.'; });
      return;
    }

    try {
      final db     = FirebaseFirestore.instance;
      final devRef = db.collection(AppConstants.colDevices)
                       .doc(widget.hub['id'] as String);

      await db.runTransaction((tx) async {
        final snap = await tx.get(devRef);

        // Guard: device must exist and still be unclaimed
        if (!snap.exists) {
          throw Exception('Device no longer exists.');
        }
        final currentOwner = (snap.data()?['ownerId'] as String?) ?? '';
        if (currentOwner.isNotEmpty) {
          throw Exception(
              'This hub was just claimed by another user. Please search again.');
        }

        tx.update(devRef, {
          'ownerId':    uid,
          'claimCode':  widget.hub['claimCode'],   // checked by Firestore rules
          'deviceName': _nameCtrl.text.trim(),
          'location':   _locCtrl.text.trim(),
          'status':     AppConstants.statusActive,
          'claimedAt':  FieldValue.serverTimestamp(),
          'updatedAt':  FieldValue.serverTimestamp(),
        });
      });

      if (mounted) Navigator.pop(context, true);
    } on FirebaseException catch (e) {
      setState(() { _saving = false; _error = e.message ?? e.toString(); });
    } catch (e) {
      setState(() { _saving = false; _error = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hwId = widget.hub['hardwareId'] as String? ?? '';

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Claim this hub',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20,
              color: AppColors.primary, letterSpacing: -0.3)),
      content: SizedBox(width: 340, child: Form(key: _formKey, child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Hub ID badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F7FA),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              const Icon(Icons.memory_outlined,
                  size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(hwId,
                    style: const TextStyle(fontSize: 11,
                        fontFamily: 'monospace',
                        color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
          const SizedBox(height: 14),

          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.critical),
              ),
              child: Row(children: [
                const Icon(Icons.error_outline,
                    color: AppColors.critical, size: 16),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!,
                    style: const TextStyle(
                        color: AppColors.critical, fontSize: 12))),
              ]),
            ),
            const SizedBox(height: 10),
          ],

          // Device name
          TextFormField(
            controller: _nameCtrl,
            decoration: _inputDecor('Device Name', Icons.water_outlined,
                hint: 'e.g. Rooftop Tank'),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Device name is required' : null,
          ),
          const SizedBox(height: 10),

          // Location
          TextFormField(
            controller: _locCtrl,
            decoration: _inputDecor('Location (optional)',
                Icons.location_on_outlined,
                hint: 'e.g. Building A, 3rd Floor'),
          ),
        ],
      ))),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _saving ? null : _claim,
          child: _saving
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text('Claim Hub',
                  style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  InputDecoration _inputDecor(String label, IconData icon, {String? hint}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 18),
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}

// ── "Set up a new hub" help ───────────────────────────────────────────────────
class _NewHubHelp extends StatelessWidget {
  const _NewHubHelp();

  static const _steps = [
    'Power on the hub. A new hub opens its own Wi-Fi hotspot named '
        '"AquaDrops-XXXX".',
    'On your phone, connect to that hotspot (password Aquadrops@123). '
        'The setup page opens by '
        'itself (or open http://192.168.4.1 in your browser).',
    'Pick your home Wi-Fi, enter its password and tap Save.',
    'Note the 6-character device code shown on the setup page.',
    'Reconnect your phone to your home Wi-Fi or mobile data, wait about '
        'a minute, then enter the device code here and tap Find.',
    'If the hotspot comes back, the password was wrong — connect to it '
        'again and re-enter it. Hold the hub\'s BOOT button for 10 seconds '
        'to start Wi-Fi setup over.',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F7FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        leading: const Icon(Icons.help_outline_rounded,
            color: AppColors.primary, size: 20),
        title: const Text('Set up a new hub',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                color: AppColors.primary)),
        subtitle: const Text('New hub? Connect it to Wi-Fi first',
            style: TextStyle(fontSize: 12, color: Color(0xFF4A5D70))),
        children: [
          for (var i = 0; i < _steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 22, height: 22,
                  margin: const EdgeInsets.only(right: 10, top: 1),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                      color: AppColors.primary, shape: BoxShape.circle),
                  child: Text('${i + 1}',
                      style: const TextStyle(fontSize: 11,
                          fontWeight: FontWeight.w800, color: Colors.white)),
                ),
                Expanded(child: Text(_steps[i],
                    style: const TextStyle(fontSize: 13, height: 1.45,
                        color: Color(0xFF334155)))),
              ]),
            ),
        ],
      ),
    ));
  }
}
