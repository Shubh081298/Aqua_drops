import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_providers.dart';
import '../../auth/repositories/auth_repository.dart';
import '../../auth/widgets/confirm_sign_out.dart';
import '../providers/super_admin_providers.dart';
import '../../../app_colors.dart';
import '../../../theme/appearance_card.dart';
import '../../../app_constants.dart';
import '../../user/providers/user_device_provider.dart';
import 'owners_screen.dart';
import '../../../widgets/page_header.dart';


// ── Local aliases (keep screens readable) ─────────────────────────────────────
Color get _primary   => AppColors.primary;
Color get _bg        => AppColors.background;
Color get _cardBg    => AppColors.card;
Color get _border    => AppColors.border;
Color get _textDark  => AppColors.textPrimary;
Color get _textGrey  => AppColors.textSecondary;
const _success   = AppColors.success;
const _warning   = AppColors.warning;
const _critical  = AppColors.critical;

class SuperAdminDashboard extends ConsumerStatefulWidget {
  const SuperAdminDashboard({super.key});
  @override
  ConsumerState<SuperAdminDashboard> createState() => _SuperAdminDashboardState();
}

class _SuperAdminDashboardState extends ConsumerState<SuperAdminDashboard> {
  int _selectedIndex = 0;

  static const _navItems = <_NavItem>[
    _NavItem(icon: Icons.dashboard_outlined,      label: 'Dashboard'),
    _NavItem(icon: Icons.people_outline, label: 'Owners'),
    _NavItem(icon: Icons.devices_other_outlined,  label: 'Devices'),
    _NavItem(icon: Icons.person_outline,           label: 'Users'),
    _NavItem(icon: Icons.notifications_outlined,  label: 'Alerts'),
    _NavItem(icon: Icons.settings_outlined,        label: 'Settings'),
    
  ];

  Future<void> _signOut() async {
    if (!await confirmSignOut(context)) return;
    await ref.read(authRepositoryProvider).signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    final name   = ref.watch(userDisplayNameProvider) ?? 'Super Admin';
    final isWide = MediaQuery.of(context).size.width >= 760;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,   // dark status-bar icons on the white header
      child: Scaffold(
        backgroundColor: _bg,
        appBar: _buildAppBar(name, isWide),
        body: isWide
            ? Row(children: [_Sidebar(items: _navItems, selected: _selectedIndex, onSelect: (i) => setState(() => _selectedIndex = i), onLogout: _signOut), Expanded(child: _body())])
            : _body(),
        bottomNavigationBar: isWide ? null : _buildBottomNav(),
      ),
    );
  }

  // ── White top bar with subtle bottom border ───────────────────────────────
  PreferredSizeWidget _buildAppBar(String name, bool isWide) {
    final top = MediaQuery.of(context).padding.top;   // status bar / notch inset
    return PreferredSize(
      preferredSize: Size.fromHeight(56 + top),
      child: Container(
        height: 56 + top,
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border(
            bottom: BorderSide(color: _border, width: 1),
          ),
        ),
        padding: EdgeInsets.only(left: 20, right: 20, top: top),
        child: Row(children: [
          // On narrow: logo + app name in topbar
          if (!isWide) ...[
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border),
              ),
              padding: const EdgeInsets.all(3),
              child: Image.asset(AppConstants.logoIcon, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(
                      Icons.water_drop, color: _primary, size: 18)),
            ),
            const SizedBox(width: 10),
            Flexible(child: Text(AppConstants.appName,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                    color: _textDark))),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: _primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Super Admin',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                      color: _primary)),
            ),
          ],
          const Spacer(),
          // User chip
          if (isWide) ...[
            Icon(Icons.person_outline, size: 16, color: Colors.grey[500]),
            const SizedBox(width: 6),
            Text(name, style: TextStyle(fontSize: 13, color: Colors.grey[600])),
            const SizedBox(width: 16),
          ],
          // Sign out: icon only on phones so it never crowds the title
          if (!isWide)
            IconButton(
              onPressed: _signOut,
              tooltip: 'Sign out',
              icon: Icon(Icons.logout, size: 20, color: _primary),
              visualDensity: VisualDensity.compact,
            )
          else
          OutlinedButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout, size: 15),
            label: const Text('Sign out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _textGrey,
              side: BorderSide(color: _border),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              textStyle: const TextStyle(fontSize: 12),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildBottomNav() {
    final mq = MediaQuery.of(context);
    // Keep the 6 labels on one line even when the phone's font size is large.
    return MediaQuery(
      data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.0)),
      child: NavigationBarTheme(
        data: const NavigationBarThemeData(
          labelTextStyle: WidgetStatePropertyAll(
              TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (i) => setState(() => _selectedIndex = i),
          backgroundColor: AppColors.card,
          indicatorColor: _primary.withValues(alpha: 0.12),
          destinations: _navItems.map((n) => NavigationDestination(icon: Icon(n.icon), label: n.label)).toList(),
        ),
      ),
    );
  }

  Widget _body() => switch (_selectedIndex) {
    0 => const _DashboardTab(),
    1 => const OwnersScreen(),
    2 => const _DevicesTab(),
    3 => const _UsersTab(),
    4 => const _AlertsTab(),
    5 => _SettingsTab(onSignOut: _signOut),
    _ => _ComingSoon(label: _navItems[_selectedIndex].label),
  };
}

// ── Sidebar · fixed 240px dark navy ───────────────────────────────────────────
class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.items, required this.selected, required this.onSelect, required this.onLogout});
  final List<_NavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      color: _primary, // deep navy #102D4A
      child: Column(children: [
        // ── Logo / brand area ──
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
          ),
          child: Row(children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF1677B8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.water_drop, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(AppConstants.appName,
                    style: TextStyle(color: Colors.white, fontSize: 14,
                        fontWeight: FontWeight.w700)),
                Text('Super Admin',
                    style: TextStyle(color: Colors.white38, fontSize: 10,
                        letterSpacing: 0.5)),
              ],
            ),
          ]),
        ),

        const SizedBox(height: 8),

        // ── Nav items ──
        ...items.asMap().entries.map((e) => _SidebarTile(
            item: e.value, selected: selected == e.key,
            onTap: () => onSelect(e.key))),

        const Spacer(),

        // ── Logout ──
        Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: _SidebarTile(
            item: const _NavItem(icon: Icons.logout, label: 'Sign Out'),
            selected: false,
            onTap: onLogout,
            danger: true,
          ),
        ),
      ]),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({required this.item, required this.selected,
      required this.onTap, this.danger = false});
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    // On navy bg: selected = white bg pill, unselected = white60 text, danger = red-ish
    final isSelected = selected && !danger;
    final iconColor = danger
        ? const Color(0xFFFF6B6B)
        : isSelected
            ? const Color(0xFF1677B8)
            : Colors.white60;
    final textColor = danger
        ? const Color(0xFFFF6B6B)
        : isSelected
            ? Colors.white
            : Colors.white60;
    final bgColor = isSelected
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          hoverColor: Colors.white.withValues(alpha: 0.06),
          splashColor: Colors.white.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              // Active indicator bar
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 3,
                height: 18,
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF1677B8) : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Icon(item.icon, size: 18, color: iconColor),
              const SizedBox(width: 10),
              Text(item.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: textColor,
                  )),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── Dashboard Tab ──────────────────────────────────────────────────────────────
class _DashboardTab extends ConsumerWidget {
  const _DashboardTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owners = ref.watch(totalOwnersProvider);
    final devices       = ref.watch(totalDevicesProvider);
    final online        = ref.watch(onlineDevicesProvider);
    final alerts        = ref.watch(activeAlertsProvider);
    final recentOwners = ref.watch(allOwnersProvider);

    final totalDev   = devices.valueOrNull ?? 0;
    final onlineDev  = online.valueOrNull ?? 0;
    final offlineDev = totalDev - onlineDev;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

        const PageHeader(
            title: 'Dashboard',
            subtitle: 'System overview of all owners and devices'),
        const SizedBox(height: 20),

        // ── Stat cards ──
        LayoutBuilder(builder: (ctx, bc) {
          final cols = bc.maxWidth > 600 ? 4 : 2;
          return GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 120,
            ),
            children: [
              _StatCard(label: 'Total Owners', icon: Icons.people_outline,          color: _primary,  value: owners),
              _StatCard(label: 'Total Devices',   icon: Icons.devices_other_outlined,  color: _primary,  value: devices),
              _StatCard(label: 'Online Devices',  icon: Icons.wifi,                    color: _success,  value: online),
              _StatCard(label: 'Active Alerts',   icon: Icons.notifications_active_outlined, color: _critical, value: alerts),
            ],
          );
        }),

        const SizedBox(height: 20),

        // ── Device status (one card: donut + breakdown) ──
        const _DeviceStatusCard(),

        const SizedBox(height: 24),

        // ── Customer table ──
        Text('Owner Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _primary, letterSpacing: -0.3)),
        const SizedBox(height: 10),
        _OwnerTable(stream: recentOwners),
      ]),
    );
  }
}

// ── Device status: donut + breakdown in one card, one row ─────────────────────
class _DeviceStatusCard extends ConsumerWidget {
  const _DeviceStatusCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total    = ref.watch(totalDevicesProvider).valueOrNull    ?? 0;
    final online   = ref.watch(onlineDevicesProvider).valueOrNull   ?? 0;
    final inactive = ref.watch(inactiveDevicesProvider).valueOrNull ?? 0;
    final offline  = (total - online - inactive).clamp(0, total);
    final pct      = total == 0 ? 0 : (online / total * 100).round();
    final small    = MediaQuery.of(context).size.width < 480;
    final donut    = small ? 120.0 : 150.0;

    return _Card(
      title: 'Device Status',
      child: total == 0
          ? SizedBox(height: 100, child: Center(
              child: Text('No devices yet', style: TextStyle(color: _textGrey))))
          : Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                SizedBox(
                  width: donut, height: donut,
                  child: Stack(alignment: Alignment.center, children: [
                    PieChart(PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: donut * 0.32,
                      sections: [
                        if (online > 0)
                          PieChartSectionData(value: online.toDouble(), color: _success, title: '', radius: small ? 18 : 22),
                        if (offline > 0)
                          PieChartSectionData(value: offline.toDouble(), color: _warning, title: '', radius: small ? 18 : 22),
                        if (inactive > 0)
                          PieChartSectionData(value: inactive.toDouble(), color: _border, title: '', radius: small ? 18 : 22),
                      ],
                    )),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('$pct%', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _textDark)),
                      Text('Online', style: TextStyle(fontSize: 11, color: _textGrey)),
                    ]),
                  ]),
                ),
                SizedBox(width: small ? 16 : 28),
                Expanded(child: Column(children: [
                  _StatusRow(color: _success, label: 'Online',   count: online,   total: total),
                  const SizedBox(height: 12),
                  _StatusRow(color: _warning, label: 'Offline',  count: offline,  total: total),
                  const SizedBox(height: 12),
                  _StatusRow(color: _border,  label: 'Inactive', count: inactive, total: total),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, color: _border),
                  ),
                  Row(children: [
                    Expanded(child: Text('Total', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textDark))),
                    Text('$total devices', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textDark)),
                  ]),
                ])),
              ]),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 10,
                  child: Row(children: [
                    if (online > 0)   Expanded(flex: online,   child: Container(color: _success)),
                    if (offline > 0)  Expanded(flex: offline,  child: Container(color: _warning)),
                    if (inactive > 0) Expanded(flex: inactive, child: Container(color: _border)),
                  ]),
                ),
              ),
            ]),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.color, required this.label,
      required this.count, required this.total});
  final Color  color;
  final String label;
  final int    count;
  final int    total;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0 : (count / total * 100).round();
    return Row(children: [
      Container(width: 10, height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Expanded(child: Text(label,
          style: TextStyle(fontSize: 13, color: _textGrey))),
      Text('$count · $pct%',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
              color: _textDark)),
    ]);
  }
}

// ── Customer table ─────────────────────────────────────────────────────────────
class _OwnerTable extends StatelessWidget {
  const _OwnerTable({required this.stream});
  final AsyncValue<List<Map<String, dynamic>>> stream;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: _cardBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)),
      child: stream.when(
        loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Padding(padding: const EdgeInsets.all(16), child: Text('Error: $e', style: const TextStyle(color: _critical))),
        data: (list) {
          if (list.isEmpty) {
            return Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No owners yet. Add one to get started.', style: TextStyle(color: _textGrey))),
            );
          }
          return Column(children: [
            // Header row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
              child: Row(children: [
                Expanded(flex: 3, child: Text('Owner',  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                Expanded(flex: 2, child: Text('Devices',   style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                Expanded(flex: 2, child: Text('Status',    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                SizedBox(width: 72, child: Text('Action',  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
              ]),
            ),
            Divider(height: 1, color: _border),
            ...list.asMap().entries.map((e) {
              final c      = e.value;
              final isLast = e.key == list.length - 1;
              final active = (c['status'] as String? ?? 'active') == 'active';
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(children: [
                    Expanded(flex: 3, child: Row(children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: _primary.withValues(alpha: 0.1),
                        child: Text((c['name'] as String? ?? '?')[0].toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primary)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c['name'] as String? ?? 'Unknown', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _textDark), overflow: TextOverflow.ellipsis),
                        Text(c['email'] as String? ?? '', style: TextStyle(fontSize: 11, color: _textGrey), overflow: TextOverflow.ellipsis),
                      ])),
                    ])),
                    Expanded(flex: 2, child: Text('Not set', style: TextStyle(color: _textGrey, fontSize: 13))),
                    Expanded(flex: 2, child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: active ? AppColors.tintGreen : AppColors.tintRed, borderRadius: BorderRadius.circular(10)),
                      child: Text(active ? 'Active' : 'Inactive', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? _success : _critical)),
                    )),
                    SizedBox(width: 72, child: OutlinedButton(
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: AppColors.card,
                        shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                        builder: (_) => _OwnerDetailSheet(owner: c),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _primary,
                        side: BorderSide(color: _primary),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(fontSize: 12),
                      ),
                      child: const Text('View'),
                    )),
                  ]),
                ),
                if (!isLast) Divider(height: 1, color: _border),
              ]);
            }),
          ]);
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// OWNER DETAIL SHEET (from dashboard owner table "View" button)
// ═══════════════════════════════════════════════════════════════════════════════
class _OwnerDetailSheet extends ConsumerWidget {
  const _OwnerDetailSheet({required this.owner});
  final Map<String, dynamic> owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId      = owner['id'] as String? ?? '';
    final devicesAsync = ref.watch(ownerDevicesProvider(ownerId));
    final active       = (owner['status'] as String? ?? 'active') == 'active';

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (_, ctrl) => ListView(controller: ctrl, padding: const EdgeInsets.all(20), children: [
        // Handle
        Center(child: Container(width: 36, height: 4,
            decoration: BoxDecoration(color: _border, borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 16),

        // Owner header
        Row(children: [
          CircleAvatar(radius: 24, backgroundColor: _primary.withValues(alpha: 0.1),
              child: Text((owner['name'] as String? ?? '?')[0].toUpperCase(),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primary))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(owner['name'] as String? ?? 'Unknown',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _textDark)),
            Text(owner['email'] as String? ?? '',
                style: TextStyle(fontSize: 13, color: _textGrey)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: active ? AppColors.tintGreen : AppColors.tintRed,
                borderRadius: BorderRadius.circular(10)),
            child: Text(active ? 'Active' : 'Inactive',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                    color: active ? _success : _critical)),
          ),
        ]),

        if ((owner['phone'] as String? ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            Icon(Icons.phone_outlined, size: 14, color: _textGrey),
            const SizedBox(width: 6),
            Text(owner['phone'] as String, style: TextStyle(fontSize: 13, color: _textGrey)),
          ]),
        ],

        const SizedBox(height: 20),
        Text('Assigned Devices', style: TextStyle(fontSize: 14,
            fontWeight: FontWeight.w700, color: _textDark)),
        const SizedBox(height: 10),

        devicesAsync.when(
          loading: () => const Center(child: Padding(
              padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
          error: (e, _) => Text('$e', style: const TextStyle(color: _critical)),
          data: (devices) => devices.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(10)),
                  child: Text('No devices assigned',
                      style: TextStyle(color: _textGrey)))
              : Column(children: devices.map((d) {
                  final online = ref.watch(hubOnlineProvider(d['id'] as String? ?? ''));
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _border)),
                    child: Row(children: [
                      Container(padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: _primary.withValues(alpha: 0.08), shape: BoxShape.circle),
                          child: Icon(Icons.water_drop_outlined, size: 15, color: _primary)),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(d['deviceName'] as String? ?? 'Device',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textDark)),
                        if ((d['location'] as String? ?? '').isNotEmpty)
                          Text(d['location'] as String,
                              style: TextStyle(fontSize: 11, color: _textGrey)),
                      ])),
                      Container(width: 8, height: 8,
                          decoration: BoxDecoration(
                              color: online ? _success : _warning, shape: BoxShape.circle)),
                      const SizedBox(width: 4),
                      Text(online ? 'Online' : 'Offline',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                              color: online ? _success : _warning)),
                    ]),
                  );
                }).toList()),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// DEVICES TAB
// ═══════════════════════════════════════════════════════════════════════════════
class _DevicesTab extends ConsumerStatefulWidget {
  const _DevicesTab();
  @override
  ConsumerState<_DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends ConsumerState<_DevicesTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(allDevicesStreamProvider);
    final ownersAsync  = ref.watch(allOwnersProvider);
    final ownerMap = Map.fromEntries(
        (ownersAsync.valueOrNull ?? [])
            .map((o) => MapEntry(_str(o['id']), _str(o['name']).isEmpty ? 'Not set' : _str(o['name']))));

    return Stack(children: [
      SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Header
          PageHeader(
            title: 'Devices',
            subtitle: 'All devices across owners',
            trailing: FilledButton.icon(
              onPressed: () => showDialog(
                context: context,
                builder: (_) => _AddDeviceDialog(ownerMap: ownerMap),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Device'),
              style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
            ),
          ),
          const SizedBox(height: 16),

          // Search
          TextField(
            onChanged: (v) => setState(() => _search = v.toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search by name, location or hardware ID…',
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true, fillColor: AppColors.card,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _border)),
            ),
          ),
          const SizedBox(height: 14),

          devicesAsync.when(
            loading: () => const Center(child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator())),
            error: (e, _) => Text('$e', style: const TextStyle(color: _critical)),
            data: (devices) {
              final filtered = _search.isEmpty ? devices : devices.where((d) {
                final name = (d['deviceName'] as String? ?? '').toLowerCase();
                final loc  = (d['location']   as String? ?? '').toLowerCase();
                final hw   = (d['hardwareId'] as String? ?? '').toLowerCase();
                return name.contains(_search) || loc.contains(_search) || hw.contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return Center(child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(children: [
                    Icon(Icons.devices_other_outlined, size: 48, color: Colors.grey[400]),
                    const SizedBox(height: 12),
                    Text(_search.isEmpty ? 'No devices yet · tap Add Device'
                        : 'No devices match "$_search"',
                        style: TextStyle(color: Colors.grey[600])),
                  ]),
                ));
              }

              if (MediaQuery.of(context).size.width < 640) {
                return Column(children: [
                  for (final d in filtered) ...[
                    _DeviceCard(
                      device: d,
                      ownerName: ownerMap[_str(d['ownerId'])] ?? 'Not set',
                    ),
                    const SizedBox(height: 10),
                  ],
                ]);
              }

              return Container(
                decoration: BoxDecoration(color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _border)),
                child: Column(children: [
                  // Table header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: _bg,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12))),
                    child: Row(children: [
                      Expanded(flex: 3, child: Text('Device',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                      Expanded(flex: 2, child: Text('Owner',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                      Expanded(flex: 2, child: Text('Location',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                      Expanded(flex: 2, child: Text('Status',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                      SizedBox(width: 72, child: Text('Actions',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
                    ]),
                  ),
                  Divider(height: 1, color: _border),
                  ...filtered.asMap().entries.map((e) {
                    final d      = e.value;
                    final isLast = e.key == filtered.length - 1;
                    return Column(children: [
                      _DeviceRow(
                        device: d,
                        ownerName: ownerMap[_str(d['ownerId'])] ?? 'Not set',
                      ),
                      if (!isLast) Divider(height: 1, color: _border),
                    ]);
                  }),
                ]),
              );
            },
          ),
          const SizedBox(height: 80), // FAB clearance
        ]),
      ),
    ]);
  }
}

/// Null-safe string read for Firestore maps (a missing or odd field never crashes the UI).
String _str(dynamic v) => v is String ? v : '';

void _openDeviceSheet(BuildContext context, Map<String, dynamic> device, String ownerName) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _DeviceDetailSheet(device: device, ownerName: ownerName),
    );

/// [online] must come from hubOnlineProvider (heartbeat in the last 45 s);
/// devices/{id}.hubOnline stays true after a power cut.
({String label, Color color}) _deviceState(Map<String, dynamic> d, bool online) {
  final active = (d['status'] is String ? d['status'] as String : 'active') == 'active';
  if (!active) return (label: 'Inactive', color: _warning);
  return online ? (label: 'Online', color: _success) : (label: 'Offline', color: _textGrey);
}

// Phone layout: one card per device
class _DeviceCard extends ConsumerWidget {
  const _DeviceCard({required this.device, required this.ownerName});
  final Map<String, dynamic> device;
  final String ownerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = _str(device['deviceName']).isEmpty ? 'Unnamed device' : _str(device['deviceName']);
    final hw   = _str(device['hardwareId']);
    final loc  = _str(device['location']);
    final st   = _deviceState(device,
        ref.watch(hubOnlineProvider(_str(device['id']))));

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openDeviceSheet(context, device, ownerName),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _primary))),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                    color: st.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 7, height: 7,
                      decoration: BoxDecoration(color: st.color, shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text(st.label, style: TextStyle(fontSize: 11,
                      fontWeight: FontWeight.w700, color: st.color)),
                ]),
              ),
            ]),
            if (hw.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(hw, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontFamily: 'monospace', color: _textGrey)),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.person_outline, size: 15, color: _textGrey),
              const SizedBox(width: 5),
              Flexible(child: Text(ownerName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: _textGrey))),
              const SizedBox(width: 14),
              Icon(Icons.place_outlined, size: 15, color: _textGrey),
              const SizedBox(width: 5),
              Flexible(child: Text(loc.isEmpty ? 'Not set' : loc, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: _textGrey))),
              const Spacer(),
              Icon(Icons.chevron_right, size: 20, color: _textGrey),
            ]),
          ]),
        ),
      ),
    );
  }
}

// Wide layout: one table row per device
class _DeviceRow extends ConsumerWidget {
  const _DeviceRow({required this.device, required this.ownerName});
  final Map<String, dynamic> device;
  final String ownerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = _str(device['deviceName']).isEmpty ? 'Unnamed device' : _str(device['deviceName']);
    final hw   = _str(device['hardwareId']);
    final loc  = _str(device['location']);
    final st   = _deviceState(device,
        ref.watch(hubOnlineProvider(_str(device['id']))));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textDark),
              overflow: TextOverflow.ellipsis),
          if (hw.isNotEmpty)
            Text(hw,
                style: TextStyle(fontSize: 11, fontFamily: 'monospace', color: _textGrey),
                overflow: TextOverflow.ellipsis),
        ])),
        Expanded(flex: 2, child: Text(ownerName,
            style: TextStyle(fontSize: 12, color: _textGrey),
            overflow: TextOverflow.ellipsis)),
        Expanded(flex: 2, child: Text(loc.isEmpty ? 'Not set' : loc,
            style: TextStyle(fontSize: 12, color: _textGrey),
            overflow: TextOverflow.ellipsis)),
        Expanded(flex: 2, child: Row(children: [
          Container(width: 7, height: 7,
              decoration: BoxDecoration(color: st.color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(st.label, style: TextStyle(fontSize: 11,
              fontWeight: FontWeight.w700, color: st.color)),
        ])),
        SizedBox(width: 72, child: OutlinedButton(
          onPressed: () => _openDeviceSheet(context, device, ownerName),
          style: OutlinedButton.styleFrom(
            foregroundColor: _primary,
            side: BorderSide(color: _primary),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: const TextStyle(fontSize: 12),
          ),
          child: const Text('View'),
        )),
      ]),
    );
  }
}

// ── Device detail sheet ────────────────────────────────────────────────────────
class _DeviceDetailSheet extends ConsumerWidget {
  const _DeviceDetailSheet({required this.device, required this.ownerName});
  final Map<String, dynamic> device;
  final String ownerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deviceId = device['id'] as String? ?? '';
    final statusAsync = ref.watch(deviceStatusProvider(deviceId));
    final online  = ref.watch(hubOnlineProvider(deviceId));
    final active  = (device['status'] as String? ?? 'active') == 'active';

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.85,
      builder: (_, ctrl) => ListView(controller: ctrl, padding: const EdgeInsets.all(20), children: [
        // Handle
        Center(child: Container(width: 36, height: 4,
            decoration: BoxDecoration(color: _border, borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 16),

        // Device name + status
        Row(children: [
          Container(padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(Icons.water_drop_outlined, size: 22, color: _primary)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(device['deviceName'] as String? ?? 'Device',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _textDark)),
            if ((device['location'] as String? ?? '').isNotEmpty)
              Row(children: [
                Icon(Icons.location_on_outlined, size: 12, color: _textGrey),
                const SizedBox(width: 3),
                Text(device['location'] as String,
                    style: TextStyle(fontSize: 12, color: _textGrey)),
              ]),
          ])),
          _StatusPill(online: online, active: active),
        ]),

        const SizedBox(height: 16),
        Divider(color: _border),
        const SizedBox(height: 12),

        // Info rows
        _InfoRow(label: 'Owner',       value: ownerName),
        _InfoRow(label: 'Hardware ID', value: (device['hardwareId'] as String? ?? '').isEmpty
            ? 'Not set' : device['hardwareId'] as String, mono: true),
        _InfoRow(label: 'Device ID',   value: deviceId, mono: true),

        // Live status
        const SizedBox(height: 14),
        Text('Live Status', style: TextStyle(fontSize: 13,
            fontWeight: FontWeight.w700, color: _textDark)),
        const SizedBox(height: 8),
        statusAsync.when(
          loading: () => const SizedBox(height: 40,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          error: (_, _) => Text('Could not load status',
              style: TextStyle(color: _textGrey, fontSize: 12)),
          data: (s) => s == null
              ? Text('No data yet', style: TextStyle(color: _textGrey, fontSize: 12))
              : Row(children: [
                  _MiniInfoTile(label: 'Level',
                      value: s.levelValidity == 'valid'
                          ? '${s.waterLevelPercent}%' : 'Not set',
                      color: AppColors.forLevel(s.waterLevelPercent)),
                  const SizedBox(width: 10),
                  _MiniInfoTile(label: 'Motor',
                      value: s.motorState,
                      color: AppColors.forMotorState(s.motorState, s.motorConfirmedRunning)),
                  const SizedBox(width: 10),
                  _MiniInfoTile(label: 'Last seen',
                      value: s.lastSeenAt != null ? _ago(s.lastSeenAt!) : 'Never',
                      color: _textGrey),
                ]),
        ),

        const SizedBox(height: 20),
        // Toggle active/inactive
        OutlinedButton.icon(
          onPressed: () async {
            final cur = device['status'] as String? ?? AppConstants.statusActive;
            await toggleDeviceStatus(deviceId, cur);
            if (context.mounted) Navigator.pop(context);
          },
          icon: Icon(active ? Icons.pause_circle_outline : Icons.play_circle_outline, size: 18),
          label: Text(active ? 'Deactivate Device' : 'Activate Device'),
          style: OutlinedButton.styleFrom(
            foregroundColor: active ? _warning : _success,
            side: BorderSide(color: active ? _warning : _success),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ]),
    );
  }

  String _ago(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours   < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.online, required this.active});
  final bool online, active;
  @override
  Widget build(BuildContext context) {
    final color = !active ? _warning : online ? _success : const Color(0xFF94A3B8);
    final label = !active ? 'Inactive' : online ? 'Online' : 'Offline';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      ]),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.mono = false});
  final String label, value;
  final bool mono;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      SizedBox(width: 100, child: Text(label,
          style: TextStyle(fontSize: 12, color: _textGrey))),
      Expanded(child: Text(value,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textDark,
              fontFamily: mono ? 'monospace' : null),
          overflow: TextOverflow.ellipsis)),
    ]),
  );
}

class _MiniInfoTile extends StatelessWidget {
  const _MiniInfoTile({required this.label, required this.value, required this.color});
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 10, color: _textGrey)),
      const SizedBox(height: 2),
      Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
          overflow: TextOverflow.ellipsis),
    ]),
  ));
}

// ── Add Device Dialog ──────────────────────────────────────────────────────────
class _AddDeviceDialog extends ConsumerStatefulWidget {
  const _AddDeviceDialog({required this.ownerMap});
  final Map<String, String> ownerMap;
  @override
  ConsumerState<_AddDeviceDialog> createState() => _AddDeviceDialogState();
}

class _AddDeviceDialogState extends ConsumerState<_AddDeviceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _hwCtrl   = TextEditingController();
  final _locCtrl  = TextEditingController();
  String? _ownerId;
  String _mode = AppConstants.modeAuto;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose(); _hwCtrl.dispose(); _locCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_ownerId == null) {
      setState(() => _error = 'Please select an owner');
      return;
    }
    setState(() { _saving = true; _error = null; });
    final ok = await ref.read(addOwnerProvider.notifier).addDevice(
      ownerId:        _ownerId!,
      deviceName:     _nameCtrl.text.trim(),
      location:       _locCtrl.text.trim(),
      hardwareId:     _hwCtrl.text.trim(),
      operatingMode:  _mode,
      minLevel:       AppConstants.defaultMinLevel,
      maxLevel:       AppConstants.defaultMaxLevel,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _error  = ref.read(addOwnerProvider).error ?? 'Unknown error';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Header
            Row(children: [
              Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _primary.withValues(alpha: 0.08), shape: BoxShape.circle),
                  child: Icon(Icons.add_circle_outline, color: _primary, size: 20)),
              const SizedBox(width: 10),
              Text('Add New Device', style: TextStyle(fontSize: 17,
                  fontWeight: FontWeight.w700, color: _textDark)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.close, size: 20), onPressed: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 20),

            // Device name
            TextFormField(
              controller: _nameCtrl,
              decoration: _inputDec('Device Name', Icons.water_drop_outlined),
              validator: (v) => (v?.trim().isEmpty ?? true) ? 'Required' : null,
            ),
            const SizedBox(height: 12),

            // Hardware ID
            TextFormField(
              controller: _hwCtrl,
              decoration: _inputDec('Hardware / Chip ID', Icons.memory_outlined),
              validator: (v) => (v?.trim().isEmpty ?? true) ? 'Required' : null,
            ),
            const SizedBox(height: 12),

            // Location
            TextFormField(
              controller: _locCtrl,
              decoration: _inputDec('Location (optional)', Icons.location_on_outlined),
            ),
            const SizedBox(height: 12),

            // Owner dropdown
            DropdownButtonFormField<String>(
              initialValue: _ownerId,
              decoration: _inputDec('Assign to Owner', Icons.person_outline),
              items: widget.ownerMap.entries.map((e) =>
                  DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) => setState(() { _ownerId = v; _error = null; }),
              hint: const Text('Select owner'),
            ),
            const SizedBox(height: 12),

            // Operating mode
            DropdownButtonFormField<String>(
              initialValue: _mode,
              decoration: _inputDec('Operating Mode', Icons.tune),
              items: const [
                DropdownMenuItem(value: 'auto',        child: Text('Auto')),
                DropdownMenuItem(value: 'manual',      child: Text('Manual')),
                DropdownMenuItem(value: 'status_only', child: Text('Status Only')),
              ],
              onChanged: (v) { if (v != null) setState(() => _mode = v); },
            ),

            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: _critical, fontSize: 12)),
            ],

            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _submit,
              style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: _saving
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : const Text('Create Device', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    ),
  );

  InputDecoration _inputDec(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, size: 18),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: _primary, width: 1.5)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    filled: true, fillColor: _bg,
  );
}

// ── Shared widgets ─────────────────────────────────────────────────────────────
class _StatCard extends ConsumerWidget {
  const _StatCard({required this.label, required this.icon, required this.color, required this.value});
  final String label;
  final IconData icon;
  final Color color;
  final AsyncValue<int> value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(color: _cardBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textGrey))),
          Icon(icon, size: 18, color: color),
        ]),
        value.when(
          data: (n) => Text('$n', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: color)),
          loading: () => const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2)),
          error: (_, _) => Text('Not set', style: TextStyle(fontSize: 28, color: _textGrey)),
        ),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: _cardBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _primary)),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }
}

class _NavItem {
  const _NavItem({required this.icon, required this.label});
  final IconData icon;
  final String label;
}

// ── Users tab ─────────────────────────────────────────────────────────────────
class _UsersTab extends ConsumerStatefulWidget {
  const _UsersTab();
  @override
  ConsumerState<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends ConsumerState<_UsersTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final usersAsync   = ref.watch(allUsersStreamProvider);
    final devicesAsync = ref.watch(allDevicesStreamProvider);

    return Container(
      color: _bg,
      child: Column(children: [
        // Header
        Container(
          color: _bg,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
          child: PageHeader(
            title: 'Users',
            subtitle: 'Manage admin and owner accounts',
            trailing: FilledButton.icon(
              onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const _AddUserDialog()),
              icon: const Icon(Icons.person_add, size: 16),
              label: const Text('Add User'),
              style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 9)),
            ),
          ),
        ),
        // Search
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Search by name or email…',
              prefixIcon: const Icon(Icons.search, size: 18),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _border)),
              filled: true, fillColor: _cardBg,
            ),
            onChanged: (v) => setState(() => _search = v.toLowerCase()),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(child: usersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e',
              style: const TextStyle(color: _critical))),
          data: (users) {
            // Build deviceCount map per owner
            final deviceCounts = <String, int>{};
            devicesAsync.whenData((devices) {
              for (final d in devices) {
                final oid = d['ownerId'] as String? ?? '';
                if (oid.isNotEmpty) {
                  deviceCounts[oid] = (deviceCounts[oid] ?? 0) + 1;
                }
              }
            });

            final filtered = _search.isEmpty ? users : users.where((u) {
              final name  = (u['name']  as String? ?? '').toLowerCase();
              final email = (u['email'] as String? ?? '').toLowerCase();
              return name.contains(_search) || email.contains(_search);
            }).toList();

            if (filtered.isEmpty) {
              return Center(child: Text('No users found',
                  style: TextStyle(color: _textGrey)));
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final u    = filtered[i];
                final uid  = u['id'] as String? ?? '';
                final name = u['name']  as String? ?? 'Unknown';
                final email= u['email'] as String? ?? '';
                final role = u['role']  as String? ?? '';
                final status = u['status'] as String? ?? AppConstants.statusActive;
                final isOwner = role == AppConstants.roleOwner;
                final devCount = isOwner ? (deviceCounts[uid] ?? 0) : null;
                final isActive = status == AppConstants.statusActive;

                return GestureDetector(
                  onTap: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: AppColors.card,
                    shape: const RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(20))),
                    builder: (_) => _UserDetailSheet(user: u),
                  ),
                  child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _border)),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: (isOwner ? _primary : _success)
                          .withValues(alpha: 0.12),
                      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                          style: TextStyle(fontWeight: FontWeight.bold,
                              color: isOwner ? _primary : _success)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(name, style: TextStyle(fontSize: 13,
                          fontWeight: FontWeight.w600, color: _textDark),
                          overflow: TextOverflow.ellipsis),
                      Text(email, style: TextStyle(fontSize: 11,
                          color: _textGrey),
                          overflow: TextOverflow.ellipsis),
                    ])),
                    const SizedBox(width: 8),
                    // Role badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: (isOwner ? _primary : _success)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8)),
                      child: Text(isOwner ? 'Owner' : 'Admin',
                          style: TextStyle(fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isOwner ? _primary : _success)),
                    ),
                    const SizedBox(width: 6),
                    // Device count pill (owners only)
                    if (devCount != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: _bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _border)),
                        child: Text('$devCount dev',
                            style: TextStyle(fontSize: 10,
                                fontWeight: FontWeight.w600, color: _textGrey)),
                      ),
                    const SizedBox(width: 6),
                    // Status pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: (isActive ? _success : _critical)
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8)),
                      child: Text(isActive ? 'Active' : 'Inactive',
                          style: TextStyle(fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isActive ? _success : _critical)),
                    ),
                  ]),
                  ),
                );
              },
            );
          },
        )),
      ]),
    );
  }
}

// ── Add User dialog ───────────────────────────────────────────────────────────
class _AddUserDialog extends ConsumerStatefulWidget {
  const _AddUserDialog();
  @override
  ConsumerState<_AddUserDialog> createState() => _AddUserDialogState();
}

class _AddUserDialogState extends ConsumerState<_AddUserDialog> {
  final _formKey  = GlobalKey<FormState>();
  final _nameCtr  = TextEditingController();
  final _emailCtr = TextEditingController();
  final _passCtr  = TextEditingController();
  final _phoneCtr = TextEditingController();
  String _role    = AppConstants.roleOwner;
  bool _obscure   = true;

  @override
  void dispose() {
    _nameCtr.dispose(); _emailCtr.dispose();
    _passCtr.dispose(); _phoneCtr.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(createUserProvider.notifier).createUser(
      name: _nameCtr.text, email: _emailCtr.text,
      password: _passCtr.text, role: _role,
      phone: _phoneCtr.text.trim().isEmpty ? null : _phoneCtr.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User created successfully'),
            backgroundColor: _success));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createUserProvider);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Add New User',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700,
                    color: _textDark)),
            const SizedBox(height: 20),
            // Name
            TextFormField(
              controller: _nameCtr,
              decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: 14),
            // Email
            TextFormField(
              controller: _emailCtr,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                  labelText: 'Email *',
                  border: OutlineInputBorder()),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Email is required';
                if (!v.contains('@')) return 'Enter a valid email';
                return null;
              },
            ),
            const SizedBox(height: 14),
            // Password
            TextFormField(
              controller: _passCtr,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Password *',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Password is required';
                if (v.length < 6) return 'At least 6 characters';
                return null;
              },
            ),
            const SizedBox(height: 14),
            // Role dropdown
            DropdownButtonFormField<String>(
              value: _role,
              decoration: const InputDecoration(
                  labelText: 'Role *',
                  border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: AppConstants.roleOwner,
                    child: Text('Owner')),
                DropdownMenuItem(value: AppConstants.roleSuperAdmin,
                    child: Text('Super Admin')),
              ],
              onChanged: (v) => setState(() => _role = v!),
            ),
            const SizedBox(height: 14),
            // Phone (optional)
            TextFormField(
              controller: _phoneCtr,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  border: OutlineInputBorder()),
            ),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(state.error!,
                  style: const TextStyle(color: _critical, fontSize: 12)),
            ],
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: OutlinedButton(
                  onPressed: state.isLoading ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'))),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(
                onPressed: state.isLoading ? null : _submit,
                style: FilledButton.styleFrom(backgroundColor: _primary),
                child: state.isLoading
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Create User'),
              )),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ── Edit User dialog ──────────────────────────────────────────────────────────
class _EditUserDialog extends ConsumerStatefulWidget {
  const _EditUserDialog({required this.user});
  final Map<String, dynamic> user;
  @override
  ConsumerState<_EditUserDialog> createState() => _EditUserDialogState();
}

class _EditUserDialogState extends ConsumerState<_EditUserDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameCtr  = TextEditingController(
      text: widget.user['name'] as String? ?? '');
  late final _phoneCtr = TextEditingController(
      text: widget.user['phone'] as String? ?? '');

  @override
  void dispose() { _nameCtr.dispose(); _phoneCtr.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final uid = widget.user['id'] as String? ?? '';
    final ok  = await ref.read(createUserProvider.notifier).updateUser(
      uid, name: _nameCtr.text,
      phone: _phoneCtr.text.trim().isEmpty ? null : _phoneCtr.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User updated'),
            backgroundColor: _success));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createUserProvider);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Edit User',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700,
                    color: _textDark)),
            const SizedBox(height: 20),
            TextFormField(
              controller: _nameCtr,
              decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phoneCtr,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  border: OutlineInputBorder()),
            ),
            if (state.error != null) ...[
              const SizedBox(height: 10),
              Text(state.error!,
                  style: const TextStyle(color: _critical, fontSize: 12)),
            ],
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: OutlinedButton(
                  onPressed: state.isLoading ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'))),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(
                onPressed: state.isLoading ? null : _submit,
                style: FilledButton.styleFrom(backgroundColor: _primary),
                child: state.isLoading
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Save'),
              )),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ── User Detail Sheet ─────────────────────────────────────────────────────────
class _UserDetailSheet extends ConsumerWidget {
  const _UserDetailSheet({required this.user});
  final Map<String, dynamic> user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid    = user['id']     as String? ?? '';
    final name   = user['name']   as String? ?? 'Unknown';
    final email  = user['email']  as String? ?? '';
    final phone  = user['phone']  as String?;
    final role   = user['role']   as String? ?? '';
    final status = user['status'] as String? ?? AppConstants.statusActive;
    final isOwner  = role == AppConstants.roleOwner;
    final isActive = status == AppConstants.statusActive;

    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) => SingleChildScrollView(
        controller: scrollController,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Handle bar
            Center(child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: _border, borderRadius: BorderRadius.circular(2)),
            )),
            const SizedBox(height: 20),
            // Avatar + name
            Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor:
                    (isOwner ? _primary : _success).withValues(alpha: 0.12),
                child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold,
                        color: isOwner ? _primary : _success)),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name,
                    style: TextStyle(fontSize: 16,
                        fontWeight: FontWeight.w700, color: _textDark)),
                Text(email,
                    style: TextStyle(fontSize: 12, color: _textGrey)),
              ])),
              // Role badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: (isOwner ? _primary : _success)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10)),
                child: Text(isOwner ? 'Owner' : 'Admin',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                        color: isOwner ? _primary : _success)),
              ),
            ]),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            // Details list
            if (phone != null && phone.isNotEmpty)
              _DetailRow(icon: Icons.phone_outlined, label: 'Phone', value: phone),
            _DetailRow(
              icon: isActive ? Icons.check_circle_outline : Icons.block,
              label: 'Status',
              value: isActive ? 'Active' : 'Inactive',
              valueColor: isActive ? _success : _critical,
            ),
            const SizedBox(height: 20),
            // Edit button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  showDialog(
                    context: context,
                    builder: (_) => _EditUserDialog(user: user),
                  );
                },
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit Name / Phone'),
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12)),
              ),
            ),
            const SizedBox(height: 10),
            // Deactivate / Activate button
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text(isActive ? 'Deactivate User?' : 'Activate User?'),
                      content: Text(isActive
                          ? 'This will prevent $name from logging in.'
                          : 'This will restore $name\'s access.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel')),
                        FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: FilledButton.styleFrom(
                                backgroundColor:
                                    isActive ? _critical : _success),
                            child: Text(isActive ? 'Deactivate' : 'Activate')),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                  await ref
                      .read(createUserProvider.notifier)
                      .toggleStatus(uid, status);
                  if (context.mounted) Navigator.pop(context);
                },
                icon: Icon(isActive ? Icons.block : Icons.check_circle_outline,
                    size: 16),
                label: Text(isActive ? 'Deactivate User' : 'Activate User'),
                style: FilledButton.styleFrom(
                    backgroundColor: isActive ? _critical : _success,
                    padding: const EdgeInsets.symmetric(vertical: 12)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });
  final IconData icon;
  final String   label;
  final String   value;
  final Color?   valueColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(children: [
      Icon(icon, size: 16, color: _textGrey),
      const SizedBox(width: 8),
      Text('$label: ', style: TextStyle(fontSize: 13, color: _textGrey)),
      Expanded(child: Text(value,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
              color: valueColor ?? _textDark),
          overflow: TextOverflow.ellipsis)),
    ]),
  );
}

// ── Alerts tab ────────────────────────────────────────────────────────────────
class _AlertsTab extends ConsumerStatefulWidget {
  const _AlertsTab();
  @override
  ConsumerState<_AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends ConsumerState<_AlertsTab> {
  String _filter = 'all'; // 'all' | 'active' | 'resolved'

  @override
  Widget build(BuildContext context) {
    final alertsAsync  = ref.watch(allAlertsStreamProvider);
    final devicesAsync = ref.watch(allDevicesStreamProvider);

    // Build deviceName lookup map
    final deviceNames = <String, String>{};
    devicesAsync.whenData((devices) {
      for (final d in devices) {
        deviceNames[d['id'] as String? ?? ''] =
            d['deviceName'] as String? ?? 'Unknown Device';
      }
    });

    return Container(
      color: _bg,
      child: Column(children: [
        // Header + filter
        Container(
          color: _bg,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PageHeader(
              title: 'Alerts',
              subtitle: alertsAsync.maybeWhen(
                data: (alerts) {
                  final n = alerts.where((a) =>
                      (a['status'] as String?) == AppConstants.alertActive).length;
                  return n == 0 ? 'No active alerts' : '$n active alert${n == 1 ? '' : 's'}';
                },
                orElse: () => 'All device alerts',
              ),
            ),
            const SizedBox(height: 10),
            _AdminFilterBar(selected: _filter,
                onChanged: (f) => setState(() => _filter = f)),
          ]),
        ),
        Divider(height: 1, color: _border),
        Expanded(child: alertsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e\n\nNote: a Firestore collection group index on "alerts.createdAt" may be required.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _critical, fontSize: 12))),
          data: (alerts) {
            final filtered = _applyFilter(alerts);
            if (filtered.isEmpty) {
              return Center(child: Column(
                  mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.notifications_off_outlined, size: 48,
                    color: Colors.grey[400]),
                const SizedBox(height: 12),
                Text(_filter == 'active' ? 'No active alerts' : 'No alerts',
                    style: TextStyle(fontSize: 15, color: Colors.grey[600])),
              ]));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _AdminAlertRow(
                alert: filtered[i],
                deviceName: deviceNames[filtered[i]['deviceId'] as String? ?? '']
                    ?? 'Unknown Device',
              ),
            );
          },
        )),
      ]),
    );
  }

  List<Map<String, dynamic>> _applyFilter(List<Map<String, dynamic>> all) =>
      switch (_filter) {
        'active'   => all.where((a) =>
            (a['status'] as String?) == AppConstants.alertActive).toList(),
        'resolved' => all.where((a) {
            final s = a['status'] as String?;
            return s == AppConstants.alertResolved ||
                   s == AppConstants.alertAcknowledged;
          }).toList(),
        _          => all,
      };
}

class _AdminFilterBar extends StatelessWidget {
  const _AdminFilterBar({required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Row(children: [
    for (final (id, label) in [
      ('all', 'All'), ('active', 'Active'), ('resolved', 'Resolved'),
    ]) ...[
      GestureDetector(
        onTap: () => onChanged(id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected == id ? _primary : AppColors.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected == id ? _primary : _border)),
          child: Text(label, style: TextStyle(fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected == id ? Colors.white : _textGrey)),
        ),
      ),
      if (id != 'resolved') const SizedBox(width: 8),
    ],
  ]);
}

class _AdminAlertRow extends StatelessWidget {
  const _AdminAlertRow({required this.alert, required this.deviceName});
  final Map<String, dynamic> alert;
  final String deviceName;

  @override
  Widget build(BuildContext context) {
    final type    = alert['alertType'] as String? ?? 'unknown';
    final status  = alert['status']    as String? ?? AppConstants.alertActive;
    final ts      = (alert['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final isActive = status == AppConstants.alertActive;
    final meta    = _meta(type);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: isActive
                ? meta.color.withValues(alpha: 0.35) : _border),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: meta.color.withValues(alpha: 0.1),
              shape: BoxShape.circle),
          child: Icon(meta.icon, size: 16, color: meta.color),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(meta.title, style: TextStyle(fontSize: 13,
              fontWeight: FontWeight.w700, color: meta.color)),
          const SizedBox(height: 2),
          Text(deviceName, style: TextStyle(fontSize: 11,
              color: _textGrey)),
          Text(_fmtTime(ts), style: TextStyle(fontSize: 11,
              color: _textGrey)),
        ])),
        // Status pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
              color: _statusColor(status).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: _statusColor(status).withValues(alpha: 0.4))),
          child: Text(_statusLabel(status), style: TextStyle(fontSize: 10,
              fontWeight: FontWeight.w700,
              color: _statusColor(status))),
        ),
      ]),
    );
  }

  _AlertMeta _meta(String type) => switch (type) {
    AppConstants.alertCriticalLow    => _AlertMeta(Icons.warning_rounded,         'Critical Low',    _critical),
    AppConstants.alertMotorAutoStart => _AlertMeta(Icons.play_circle_outline,     'Motor Started',   _warning),
    AppConstants.alertTankFull       => _AlertMeta(Icons.water_damage_outlined,   'Tank Full',       _success),
    AppConstants.alertDryRun         => _AlertMeta(Icons.error_outline_rounded,   'Dry Run',         _critical),
    AppConstants.alertNodeOffline    => _AlertMeta(Icons.wifi_off_rounded,        'Hub Offline',     _textGrey),
    AppConstants.alertMotorOverload  => _AlertMeta(Icons.bolt_outlined,           'Motor Overload',  _critical),
    _                                => _AlertMeta(Icons.notifications_outlined,  'Alert',           _primary),
  };

  Color  _statusColor(String s) => switch (s) {
    AppConstants.alertActive       => _critical,
    AppConstants.alertAcknowledged => _warning,
    AppConstants.alertResolved     => _success,
    _                              => _textGrey,
  };

  String _statusLabel(String s) => switch (s) {
    AppConstants.alertActive       => '● Active',
    AppConstants.alertAcknowledged => '✓ Acked',
    AppConstants.alertResolved     => '✓ Resolved',
    _                              => s,
  };

  String _fmtTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1)  return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours   < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _AlertMeta {
  const _AlertMeta(this.icon, this.title, this.color);
  final IconData icon;
  final String   title;
  final Color    color;
}

// ── Placeholder screens ────────────────────────────────────────────────────────
class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.construction_outlined, size: 48, color: Colors.grey[400]),
      const SizedBox(height: 12),
      Text('$label · coming soon', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
    ]),
  );
}

class _SettingsTab extends ConsumerWidget {
  const _SettingsTab({required this.onSignOut});
  final VoidCallback onSignOut;

  static const _indexChecklist = [
    ('devices (createdAt desc)',           'allDevicesStreamProvider'),
    ('users (createdAt desc)',             'allUsersStreamProvider'),
    ('alerts (collectionGroup, createdAt desc)', 'allAlertsStreamProvider'),
    ('devices/*/motorLogs (startedAt desc)', 'motorLogsProvider'),
    ('devices/*/history (timestamp asc)',  'deviceDailyStatsProvider'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          const PageHeader(title: 'Settings', subtitle: 'App info and your admin account'),
          const SizedBox(height: 20),
          const AppearanceCard(),
          const SizedBox(height: 12),
          // ── App info ────────────────────────────────────────────
          _SettingsCard(
            title: 'App Info',
            icon: Icons.info_outline_rounded,
            children: [
              _InfoRow(label: 'App',     value: AppConstants.appName),
              _InfoRow(label: 'Version', value: AppConstants.appVersion),
              _InfoRow(label: 'Build',   value: 'Phase 7'),
            ],
          ),
          const SizedBox(height: 16),

          // ── Admin account ────────────────────────────────────────
          _SettingsCard(
            title: 'Admin Account',
            icon: Icons.admin_panel_settings_outlined,
            children: [
              profileAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(),
                ),
                error: (e, _) => Text('Error: $e',
                    style: const TextStyle(color: _critical, fontSize: 13)),
                data: (p) {
                  if (p == null) return const Text('Not set');
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InfoRow(label: 'Name',  value: p['name']  as String? ?? 'Not set'),
                      _InfoRow(label: 'Email', value: p['email'] as String? ?? 'Not set'),
                      _InfoRow(label: 'Role',  value: p['role']  as String? ?? 'Not set'),
                    ],
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Firestore index checklist ────────────────────────────
          _SettingsCard(
            title: 'Required Firestore Indexes',
            icon: Icons.storage_outlined,
            children: [
              Text(
                'Create composite indexes in Firebase Console → Firestore → Indexes.',
                style: TextStyle(fontSize: 12, color: _textGrey),
              ),
              const SizedBox(height: 10),
              ..._indexChecklist.map((e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  const Icon(Icons.check_box_outline_blank_rounded,
                      size: 16, color: _warning),
                  const SizedBox(width: 8),
                  Expanded(child: Text(e.$1,
                      style: TextStyle(fontSize: 12, color: _textDark))),
                ]),
              )),
            ],
          ),
          const SizedBox(height: 16),

          // ── Sign out ─────────────────────────────────────────────
          _SettingsCard(
            title: 'Session',
            icon: Icons.power_settings_new_outlined,
            children: [
              OutlinedButton.icon(
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded, size: 17),
                label: const Text('Sign Out'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _critical,
                  side: const BorderSide(color: _critical),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 12),
                ),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: _cardBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _border),
    ),
    padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, size: 15, color: _primary),
        const SizedBox(width: 7),
        Text(title, style: TextStyle(fontSize: 13,
            fontWeight: FontWeight.w700, color: _textDark,
            letterSpacing: 0.2)),
      ]),
      const SizedBox(height: 12),
      ...children,
    ]),
  );
}

