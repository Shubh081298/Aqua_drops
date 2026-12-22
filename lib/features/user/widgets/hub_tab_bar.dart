import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app_colors.dart';
import '../../../models/device_model.dart';
import '../providers/user_device_provider.dart';
import '../screens/search_hub_sheet.dart';
import '../../../l10n/l10n.dart';

/// Horizontal strip of hub "tabs" shown under the dashboard app bar.
/// One tab per hub (custom name + live online dot) and a trailing "+ Add Hub".
/// UI only — selection state lives in the parent, data comes from the
/// existing providers.
class HubTabBar extends StatelessWidget implements PreferredSizeWidget {
  const HubTabBar({
    super.key,
    required this.devices,
    required this.selectedId,
    required this.onSelect,
  });

  final List<DeviceModel> devices;
  final String selectedId;
  final ValueChanged<DeviceModel> onSelect;

  static const double _height = 48;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _height,
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final d in devices) ...[
            _HubTab(
              device: d,
              selected: d.deviceId == selectedId,
              onTap: () => onSelect(d),
            ),
            const SizedBox(width: 8),
          ],
          _AddHubTab(onTap: () => SearchHubSheet.show(context)),
        ],
      ),
    );
  }
}

class _HubTab extends ConsumerWidget {
  const _HubTab({
    required this.device,
    required this.selected,
    required this.onTap,
  });
  final DeviceModel device;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(deviceStatusProvider(device.deviceId)).valueOrNull;
    final online = status != null && status.isOnline;
    final dot = online ? AppColors.success : AppColors.textDisabled;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.cardSubtle,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppColors.primary : AppColors.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 7, height: 7,
            decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(color: Colors.white.withValues(alpha: 0.7))
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              device.deviceName,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _AddHubTab extends StatelessWidget {
  const _AddHubTab({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.secondary.withValues(alpha: 0.5)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.add, size: 15, color: AppColors.secondary),
          SizedBox(width: 4),
          Text(context.l10n.addHubButton,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.secondary)),
        ]),
      ),
    );
  }
}
