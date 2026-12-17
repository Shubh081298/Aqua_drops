import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../user/providers/user_device_provider.dart';
import '../providers/super_admin_providers.dart';
import '../../../app_colors.dart';
import '../../../widgets/page_header.dart';
import '../../../app_constants.dart';

class OwnersScreen extends ConsumerStatefulWidget {
  const OwnersScreen({super.key});
  @override
  ConsumerState<OwnersScreen> createState() => _OwnersScreenState();
}

class _OwnersScreenState extends ConsumerState<OwnersScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final ownersAsync = ref.watch(filteredOwnersProvider);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

        // Header
        PageHeader(
          title: 'Owners',
          subtitle: 'Manage owner accounts and their devices',
          trailing: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => _showAddOwnerDialog(context),
            icon: const Icon(Icons.person_add_outlined, size: 18),
            label: const Text('Add Owner',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 16),

        // Search
        TextField(
          controller: _searchCtrl,
          decoration: InputDecoration(
            hintText: 'Search owners by name or email…',
            prefixIcon: const Icon(Icons.search, size: 20,
                color: AppColors.textSecondary),
            filled: true, fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.primary,
                    width: 1.5)),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onChanged: (v) =>
              ref.read(ownerSearchProvider.notifier).state = v,
        ),
        const SizedBox(height: 16),

        // List
        Expanded(child: ownersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(
              color: AppColors.primary)),
          error: (e, _) => Center(child: Text('Error: $e',
              style: const TextStyle(color: AppColors.critical))),
          data: (owners) {
            if (owners.isEmpty) {
              return Center(child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                Container(padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.07),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.people_outline, size: 44,
                        color: AppColors.primary)),
                const SizedBox(height: 16),
                const Text('No owners yet',
                    style: TextStyle(fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 6),
                const Text('Click "Add Owner" to create the first account.',
                    style: TextStyle(color: AppColors.textSecondary)),
              ]));
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Table header ──────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F4F8),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(children: [
                    const SizedBox(width: 52),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('OWNER', style: TextStyle(
                        fontSize: 10, fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary, letterSpacing: 0.8))),
                    const SizedBox(width: 72, child: Text('STATUS',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary, letterSpacing: 0.8))),
                    const SizedBox(width: 100, child: Text('ACTIONS',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary, letterSpacing: 0.8))),
                  ]),
                ),
                const SizedBox(height: 6),
                // ── Table body ────────────────────────────────────────────
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ListView.separated(
                        itemCount: owners.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, color: AppColors.border),
                        itemBuilder: (ctx, i) => _OwnerCard(
                          owner: owners[i],
                          onAddDevice: () => _showAddDeviceDialog(
                              context, owners[i]['id'] as String,
                              owners[i]['name'] as String? ?? ''),
                          onToggleStatus: () {
                            ref.read(addOwnerProvider.notifier).toggleOwnerStatus(
                              owners[i]['id'] as String,
                              owners[i]['status'] as String? ?? 'active',
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        )),
      ]),
    );
  }

  void _showAddOwnerDialog(BuildContext ctx) {
    showDialog(context: ctx, barrierDismissible: false,
        builder: (_) => const _AddOwnerDialog());
  }

  void _showAddDeviceDialog(BuildContext ctx, String ownerId, String ownerName) {
    showDialog(context: ctx, barrierDismissible: false,
        builder: (_) => _AddDeviceDialog(ownerId: ownerId,
            ownerName: ownerName));
  }
}

// ── Owner Card ────────────────────────────────────────────────────────────────
class _OwnerCard extends ConsumerWidget {
  const _OwnerCard({
    required this.owner,
    required this.onAddDevice,
    required this.onToggleStatus,
  });
  final Map<String, dynamic> owner;
  final VoidCallback onAddDevice;
  final VoidCallback onToggleStatus;

  /// Super Admin approves / rejects a pending registration.
  Future<void> _decide(String uid, String status) =>
      FirebaseFirestore.instance
          .collection(AppConstants.colUsers)
          .doc(uid)
          .update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId  = owner['id'] as String;
    final name     = owner['name']   as String? ?? 'Unknown';
    final email    = owner['email']  as String? ?? '';
    final phone    = owner['phone']  as String?;
    final status   = owner['status'] as String? ?? 'active';
    final active   = status == AppConstants.statusActive;
    final pending  = status == 'pending';
    final created  = (owner['createdAt'] as Timestamp?)?.toDate();
    final (badgeText, badgeColor) = switch (status) {
      'active'   => ('Active',    AppColors.success),
      'pending'  => ('Pending',   AppColors.warning),
      'rejected' => ('Rejected',  AppColors.critical),
      _          => ('Suspended', AppColors.textSecondary),
    };
    final initials = name.trim().split(' ')
        .where((s) => s.isNotEmpty).take(2)
        .map((s) => s[0].toUpperCase()).join();

    final devicesAsync = ref.watch(ownerDevicesProvider(ownerId));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Main row ────────────────────────────────────────────────────────
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          // Avatar
          Container(width: 40, height: 40, decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ), child: Center(child: Text(initials, style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w700,
              color: AppColors.primary)))),
          const SizedBox(width: 12),
          // Name + contact
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
            Text(name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                color: active ? AppColors.textPrimary : AppColors.textDisabled)),
            Text(email, style: const TextStyle(fontSize: 11,
                color: AppColors.textSecondary)),
            if (phone != null && phone.isNotEmpty)
              Text(phone, style: const TextStyle(fontSize: 11,
                  color: AppColors.textSecondary)),
            if (created != null)
              Text('Registered ${DateFormat('d MMM yyyy').format(created)}',
                  style: const TextStyle(fontSize: 10.5,
                      color: AppColors.textSecondary)),
          ])),
          // Status badge — compact, fixed width matches STATUS column header
          GestureDetector(
            onTap: pending ? null : onToggleStatus,
            child: SizedBox(
              width: 72,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                ),
                child: Text(badgeText,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                        color: badgeColor)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Add Device — fixed width matches ACTIONS column header
          if (pending)
            SizedBox(
              width: 100,
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                IconButton(
                  tooltip: 'Reject',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 20,
                      color: AppColors.critical),
                  onPressed: () => _decide(ownerId, 'rejected'),
                ),
                IconButton(
                  tooltip: 'Approve',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.check_circle_rounded, size: 22,
                      color: AppColors.success),
                  onPressed: () => _decide(ownerId, AppConstants.statusActive),
                ),
              ]),
            )
          else
          SizedBox(
            width: 100,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                alignment: Alignment.centerRight,
              ),
              onPressed: onAddDevice,
              icon: const Icon(Icons.add, size: 14),
              label: const Text('Device',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
      // ── UID row (indented under avatar) ─────────────────────────────────
      Padding(
        padding: const EdgeInsets.fromLTRB(68, 0, 16, 10),
        child: Row(children: [
          const Icon(Icons.fingerprint, size: 12, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Expanded(child: Text('UID: $ownerId',
              style: const TextStyle(fontSize: 10,
                  color: AppColors.textSecondary, fontFamily: 'monospace'),
              overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: ownerId));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('UID copied'),
                duration: Duration(seconds: 1),
                behavior: SnackBarBehavior.floating,
              ));
            },
            child: const Icon(Icons.copy_outlined, size: 12,
                color: AppColors.textSecondary),
          ),
        ]),
      ),
      // ── Devices ─────────────────────────────────────────────────────────
      devicesAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.only(bottom: 10, left: 68, right: 16),
          child: LinearProgressIndicator(color: AppColors.primary, minHeight: 2),
        ),
        error: (_, _) => const SizedBox.shrink(),
        data: (devices) {
          if (devices.isEmpty) return const SizedBox(height: 4);
          return Padding(
            padding: const EdgeInsets.fromLTRB(68, 0, 16, 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.devices_outlined, size: 11,
                    color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text('HUBS (${devices.length})',
                    style: const TextStyle(fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary, letterSpacing: 0.8)),
              ]),
              const SizedBox(height: 6),
              ...devices.map((d) => _DeviceRow(device: d)),
            ]),
          );
        },
      ),
    ]);
  }
}

// ── Device row (inside owner card) ───────────────────────────────────────────
class _DeviceRow extends ConsumerWidget {
  const _DeviceRow({required this.device});
  final Map<String, dynamic> device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status0 = ref.watch(deviceStatusProvider(device['id'] as String))
        .valueOrNull;
    final online   = status0 != null && status0.isOnline;
    final lastSeen = status0?.lastSeenAt;
    final name     = device['deviceName'] as String? ?? 'Unnamed Device';
    final location = device['location']   as String?;
    final hwId     = device['hardwareId'] as String?;
    final color    = online ? AppColors.success : AppColors.textDisabled;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        Container(width: 7, height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(fontSize: 12,
              fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          if (location != null && location.isNotEmpty)
            Text(location, style: const TextStyle(fontSize: 11,
                color: AppColors.textSecondary)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(online ? 'Online' : 'Offline',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700,
                  color: online ? AppColors.success : AppColors.textSecondary)),
          if (!online && lastSeen != null)
            Text('seen ${DateFormat('d MMM, HH:mm').format(lastSeen)}',
                style: const TextStyle(fontSize: 9.5,
                    color: AppColors.textSecondary)),
          if (hwId != null && hwId.isNotEmpty)
            Text('HW: $hwId', style: const TextStyle(fontSize: 10,
                color: AppColors.textSecondary, fontFamily: 'monospace')),
        ]),
      ]),
    );
  }
}

// ── Add Owner Dialog ──────────────────────────────────────────────────────────
class _AddOwnerDialog extends ConsumerStatefulWidget {
  const _AddOwnerDialog();
  @override
  ConsumerState<_AddOwnerDialog> createState() => _AddOwnerDialogState();
}

class _AddOwnerDialogState extends ConsumerState<_AddOwnerDialog> {
  final _formKey  = GlobalKey<FormState>();
  final _uid      = TextEditingController();
  final _name     = TextEditingController();
  final _email    = TextEditingController();
  final _phone    = TextEditingController();

  @override
  void dispose() {
    _uid.dispose(); _name.dispose(); _email.dispose(); _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(addOwnerProvider.notifier).addOwner(
      uid: _uid.text.trim(),
      name: _name.text,
      email: _email.text,
      phone: _phone.text.isEmpty ? null : _phone.text,
    );
    if (ok && mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Owner account created.'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(addOwnerProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Add Owner Account',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17,
              color: AppColors.textPrimary)),
      content: SizedBox(width: 380, child: Form(key: _formKey, child: Column(
        mainAxisSize: MainAxisSize.min, children: [
        if (state.error != null) ...[
          _ErrorBanner(state.error!), const SizedBox(height: 10),
        ],
        const _InfoBanner(
          'First create the Firebase Auth account in Firebase Console,\n'
          'then enter the UID here to link the owner profile.',
        ),
        const SizedBox(height: 10),
        _Field(ctrl: _uid, label: 'Firebase Auth UID',
            icon: Icons.fingerprint, required: true,
            hint: 'Paste UID from Firebase Console'),
        const SizedBox(height: 10),
        _Field(ctrl: _name, label: 'Full Name',
            icon: Icons.person_outline, required: true),
        const SizedBox(height: 10),
        _Field(ctrl: _email, label: 'Email Address',
            icon: Icons.email_outlined, required: true,
            keyboard: TextInputType.emailAddress),
        const SizedBox(height: 10),
        _Field(ctrl: _phone, label: 'Phone (optional)',
            icon: Icons.phone_outlined,
            keyboard: TextInputType.phone),
      ]))),
      actions: [
        TextButton(onPressed: state.isLoading ? null
            : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: state.isLoading ? null : _submit,
          child: state.isLoading
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text('Create Owner'),
        ),
      ],
    );
  }
}

// ── Add Device Dialog ─────────────────────────────────────────────────────────
class _AddDeviceDialog extends ConsumerStatefulWidget {
  const _AddDeviceDialog({required this.ownerId, required this.ownerName});
  final String ownerId;
  final String ownerName;
  @override
  ConsumerState<_AddDeviceDialog> createState() => _AddDeviceDialogState();
}

class _AddDeviceDialogState extends ConsumerState<_AddDeviceDialog> {
  final _formKey     = GlobalKey<FormState>();
  final _name        = TextEditingController();
  final _location    = TextEditingController();
  final _hardwareId  = TextEditingController();
  String _mode       = AppConstants.modeAuto;
  int    _minLevel   = 25;
  int    _maxLevel   = 100;

  @override
  void dispose() {
    _name.dispose(); _location.dispose(); _hardwareId.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(addOwnerProvider.notifier).addDevice(
      ownerId:    widget.ownerId,
      deviceName: _name.text,
      location:   _location.text,
      hardwareId: _hardwareId.text,
      operatingMode: _mode,
      minLevel:   _minLevel,
      maxLevel:   _maxLevel,
    );
    if (ok && mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Device added for ${widget.ownerName}.'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(addOwnerProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Add Device — ${widget.ownerName}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17,
              color: AppColors.textPrimary)),
      content: SizedBox(width: 380, child: Form(key: _formKey, child: Column(
        mainAxisSize: MainAxisSize.min, children: [
        if (state.error != null) ...[
          _ErrorBanner(state.error!), const SizedBox(height: 10),
        ],
        _Field(ctrl: _name, label: 'Device Name',
            icon: Icons.water_outlined, required: true,
            hint: 'e.g. Rooftop Tank'),
        const SizedBox(height: 10),
        _Field(ctrl: _location, label: 'Location',
            icon: Icons.location_on_outlined, required: true,
            hint: 'e.g. Building A, 3rd Floor'),
        const SizedBox(height: 10),
        _Field(ctrl: _hardwareId, label: 'Hardware ID',
            icon: Icons.memory_outlined, required: true,
            hint: 'ESP32 MAC / flashed ID'),
        const SizedBox(height: 14),
        // Mode selector
        const Align(alignment: Alignment.centerLeft,
            child: Text('Operating Mode',
                style: TextStyle(fontSize: 12,
                    color: AppColors.textSecondary))),
        const SizedBox(height: 6),
        _ModeSelector(selected: _mode,
            onChanged: (m) => setState(() => _mode = m)),
        const SizedBox(height: 14),
        // Thresholds
        _ThresholdRow(
          label: 'Motor ON when level ≤',
          value: _minLevel,
          min: 0, max: 50,
          onChanged: (v) => setState(() => _minLevel = v),
        ),
        const SizedBox(height: 8),
        _ThresholdRow(
          label: 'Motor OFF when level ≥',
          value: _maxLevel,
          min: 50, max: 100,
          onChanged: (v) => setState(() => _maxLevel = v),
        ),
      ]))),
      actions: [
        TextButton(onPressed: state.isLoading ? null
            : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: state.isLoading ? null : _submit,
          child: state.isLoading
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text('Add Device'),
        ),
      ],
    );
  }
}

// ── Mode Selector ─────────────────────────────────────────────────────────────
class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  static const _modes = [
    (AppConstants.modeAuto,       '⚡ Auto',        'Hub controls motor automatically'),
    (AppConstants.modeManual,     '✋ Manual',       'User controls motor manually'),
    (AppConstants.modeStatusOnly, '👁️ Status only', 'Monitor only, no motor control'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(children: _modes.map((m) {
      final (val, label, desc) = m;
      final sel = selected == val;
      return GestureDetector(
        onTap: () => onChanged(val),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: sel ? AppColors.primary.withValues(alpha: 0.07) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: sel ? AppColors.primary
                    : AppColors.border,
                width: sel ? 1.5 : 1),
          ),
          child: Row(children: [
            Container(width: 18, height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: sel ? AppColors.primary : AppColors.textDisabled,
                      width: sel ? 5 : 1.5),
                  color: Colors.white,
                )),
            const SizedBox(width: 10),
            Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: sel ? AppColors.primary : AppColors.textPrimary)),
              Text(desc, style: const TextStyle(fontSize: 11,
                  color: AppColors.textSecondary)),
            ])),
          ]),
        ),
      );
    }).toList());
  }
}

// ── Threshold Row ─────────────────────────────────────────────────────────────
class _ThresholdRow extends StatelessWidget {
  const _ThresholdRow({
    required this.label, required this.value,
    required this.min, required this.max,
    required this.onChanged,
  });
  final String label;
  final int    value, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 12,
          color: AppColors.textSecondary))),
      const SizedBox(width: 8),
      SizedBox(width: 100,
          child: Slider(
            value: value.toDouble(),
            min: min.toDouble(), max: max.toDouble(),
            divisions: (max - min) ~/ 25,
            activeColor: AppColors.primary,
            onChanged: (v) => onChanged(v.toInt()),
          )),
      SizedBox(width: 36,
          child: Text('$value%', textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w700, color: AppColors.primary))),
    ]);
  }
}

// ── Shared widgets ────────────────────────────────────────────────────────────
class _Field extends StatelessWidget {
  const _Field({
    required this.ctrl, required this.label, required this.icon,
    this.required = false, this.keyboard = TextInputType.text,
    this.hint,
  });
  final TextEditingController ctrl;
  final String   label;
  final IconData icon;
  final bool     required;
  final TextInputType keyboard;
  final String?  hint;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    );
    return TextFormField(
      controller: ctrl, keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label, hintText: hint,
        prefixIcon: Icon(icon, size: 18),
        filled: true, fillColor: const Color(0xFFF7FAFF),
        border: border, enabledBorder: border,
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      ),
      validator: required
          ? (v) => (v == null || v.trim().isEmpty) ? '$label is required' : null
          : null,
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: const Color(0xFFFFEBEB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.critical)),
    child: Row(children: [
      const Icon(Icons.error_outline, color: AppColors.critical, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
          style: const TextStyle(color: AppColors.critical, fontSize: 13))),
    ]),
  );
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: const Color(0xFFE8F4FD),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.5))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline, color: AppColors.info, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 12,
              height: 1.5))),
    ]),
  );
}
