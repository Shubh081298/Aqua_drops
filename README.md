# water_level_monitor

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Adding a new hub (owner)

1. **Power on the hub.** A hub with no saved Wi-Fi opens a hotspot named `AquaDrops-XXXX` (the last 4 characters of its MAC address, Wi-Fi password `Aquadrops@123`), plays two short chirps and blinks its LED slowly.
2. **Connect your phone to that hotspot** (password `Aquadrops@123`). Note the **device code** shown on the page. The setup page opens automatically. If it doesn't, open `http://192.168.4.1` in a browser.
3. **Choose your home Wi-Fi, enter the password and tap Save.** The hub restarts and joins your Wi-Fi. If the password was wrong, the hotspot comes back in about 40 seconds and the page says "Could not connect". Reconnect and try again.
4. **In the Aqua Drops app, tap Add Hub,** then pull Refresh until your hub appears. Pick it, enter a name and location, and claim it.
5. **Done.** The hub now appears under your devices with live status.

To change Wi-Fi later, hold the hub's **BOOT** button for 10 seconds. The hub forgets its Wi-Fi and opens the hotspot again. It stays claimed to the same owner.
