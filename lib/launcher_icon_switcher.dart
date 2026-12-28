import 'launcher_icon_switcher_platform_interface.dart';

class LauncherIconSwitcher {
  /// Initializes plugin with [icons] and [defaultIcon].
  /// Should be called before any other method.
  ///
  /// On Android, passing [androidBootstrapIcon] enables the non-exiting
  /// alias-switch mode: all alternate icons (including a disabled clone of the
  /// default icon) are reset with `COMPONENT_ENABLED_STATE_DEFAULT` instead of
  /// `COMPONENT_ENABLED_STATE_DISABLED`, while [androidBootstrapIcon] is only
  /// disabled once on the very first switch away from it.
  Future<void> initialize(
    List<String> icons,
    String defaultIcon, {
    String? androidBootstrapIcon,
  }) async {
    assert(icons.isNotEmpty, 'icons cant be empty');
    assert(icons.contains(defaultIcon), 'icons must contain defaultIcon');

    await LauncherIconSwitcherPlatform.instance.initialize(
      icons,
      defaultIcon,
      androidBootstrapIcon: androidBootstrapIcon,
    );
  }

  /// Finds out which icon is currently set
  Future<String> getCurrentIcon() =>
      LauncherIconSwitcherPlatform.instance.getCurrentIcon();

  /// Sets new [icon].
  /// If changing icon requires closing the app and [shouldKeepAlive] is true, plugin will attempt to restart the app
  Future<void> setIcon(String icon, {bool shouldKeepAlive = true}) =>
      LauncherIconSwitcherPlatform.instance
          .setIcon(icon, shouldKeepAlive: shouldKeepAlive);
}
