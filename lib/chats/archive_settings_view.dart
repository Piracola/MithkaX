//
//  archive_settings_view.dart
//
//  The archive's own settings page, exteraless's ArchiveSettingsActivity: the
//  three global privacy switches that decide what the Archive keeps.
//

import 'package:flutter/material.dart';
import 'package:mithka/l10n/app_localizations.dart';

import '../components/app_icons.dart';
import '../components/app_interactive_surface.dart';
import '../components/toast.dart';
import '../components/ui_components.dart';
import '../tdlib/json_helpers.dart';
import '../tdlib/td_client.dart';
import '../theme/app_theme.dart';

/// The switches the server keeps in `globalPrivacySettings`.
///
/// exteraless writes the whole object back on every change; so does this page,
/// so a toggle never resets a sibling the page did not touch.
class ArchiveSettingsView extends StatefulWidget {
  const ArchiveSettingsView({
    super.key,
    this.showBackButton = true,
    this.showFolderChats = true,
    this.accountSlot,
  });

  final bool showBackButton;

  /// exteraless hides the folder switch when the account has no folders beyond
  /// All: there is nothing for it to keep archived.
  final bool showFolderChats;

  /// The account whose archive this page was opened from. Settings are
  /// per-account, so the read must not follow the app's active account when the
  /// user switched away with the archive still open.
  final int? accountSlot;

  @override
  State<ArchiveSettingsView> createState() => _ArchiveSettingsViewState();
}

class _ArchiveSettingsViewState extends State<ArchiveSettingsView> {
  static const _unmutedKey = 'keep_archived_unmuted';
  static const _foldersKey = 'keep_archived_folders';
  static const _nonContactsKey = 'archive_and_mute_new_noncontact_peers';

  /// The server's whole settings object, kept so a write can echo the fields
  /// this page does not own.
  Map<String, dynamic>? _settings;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, dynamic>> _read() {
    final request = {'@type': 'getGlobalPrivacySettings'};
    final slot = widget.accountSlot;
    return slot == null
        ? TdClient.shared.query(request)
        : TdClient.shared.queryForSlot(request, slot);
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    // Reading the switches is one network round trip to Telegram. A client
    // that just woke up, or a single transient error, should not tell the user
    // their archive settings are unreadable — but a page that renders the
    // server's switches as all-off would be lying, so a second failure gets an
    // explicit error state instead.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _read();
        if (!mounted) return;
        setState(() {
          _settings = Map<String, dynamic>.from(response);
          _loading = false;
        });
        return;
      } catch (error) {
        debugPrint(
          'ArchiveSettingsView: read failed '
          '(attempt ${attempt + 1}): $error',
        );
        if (!mounted) return;
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
          if (!mounted) return;
          continue;
        }
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  bool _flag(String key) => _settings?.boolean(key) ?? false;

  Future<void> _setFlag(String key, bool value) async {
    final current = _settings;
    if (current == null || current.boolean(key) == value) return;
    // The switch answers the tap immediately; a rejected write puts it back.
    final next = Map<String, dynamic>.from(current)..[key] = value;
    setState(() => _settings = next);
    try {
      await TdClient.shared.query({
        '@type': 'setGlobalPrivacySettings',
        'settings': next,
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _settings = current);
      showToast(context, AppStringKeys.archiveSettingsSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPageScaffold(
      title: AppStringKeys.archiveSettingsTitle,
      showBackButton: widget.showBackButton,
      onBack: () => Navigator.of(context).pop(),
      child: _loading
          ? const Padding(
              padding: EdgeInsets.only(top: AppSpacing.xxl),
              child: Center(child: CircularProgressIndicator()),
            )
          : _failed
          ? _error()
          : SettingsListView(
              children: [
                _section(
                  headerKey: AppStringKeys.archiveSettingsUnmutedChats,
                  switchLabel: AppStringKeys.archiveSettingsUnmutedChatsAlways,
                  infoKey: AppStringKeys.archiveSettingsUnmutedChatsInfo,
                  key: _unmutedKey,
                  icon: HeroAppIcons.bell,
                  rowKey: 'archive-settings-unmuted',
                ),
                if (widget.showFolderChats)
                  _section(
                    headerKey: AppStringKeys.archiveSettingsFolderChats,
                    switchLabel: AppStringKeys.archiveSettingsFolderChatsAlways,
                    infoKey: AppStringKeys.archiveSettingsFolderChatsInfo,
                    key: _foldersKey,
                    icon: HeroAppIcons.folder,
                    rowKey: 'archive-settings-folders',
                  ),
                _section(
                  headerKey: AppStringKeys.archiveSettingsUnknownChats,
                  switchLabel: AppStringKeys.archiveSettingsUnknownChatsAlways,
                  infoKey: AppStringKeys.archiveSettingsUnknownChatsInfo,
                  key: _nonContactsKey,
                  icon: HeroAppIcons.userPlus,
                  rowKey: 'archive-settings-non-contacts',
                ),
              ],
            ),
    );
  }

  /// The read failed twice: say so instead of drawing three switches that
  /// would read as "off" for a server state nobody looked at.
  Widget _error() {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        AppSpacing.section * 2,
        AppSpacing.xxl,
        AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            HeroAppIcons.exclamationCircle,
            size: AppIconSize.xl,
            color: c.textTertiary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            AppStringKeys.archiveSettingsLoadFailed.l10n(context),
            textAlign: TextAlign.center,
            style: AppTextStyle.callout(c.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          AppInteractiveSurface(
            key: const ValueKey('archive-settings-retry'),
            semanticLabel: AppStringKeys.archiveSettingsRetry.l10n(context),
            onTap: _load,
            borderRadius: BorderRadius.circular(AppRadius.control),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Text(
                AppStringKeys.archiveSettingsRetry.l10n(context),
                style: AppTextStyle.callout(
                  AppTheme.brand,
                  weight: AppTextWeight.medium,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section({
    required String headerKey,
    required String switchLabel,
    required String infoKey,
    required String key,
    required AppIconData icon,
    required String rowKey,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSection(
          titleKey: headerKey,
          rows: [
            SettingsSwitchRow(
              key: ValueKey(rowKey),
              title: AppStrings.t(switchLabel),
              value: _flag(key),
              leading: SettingsLeadingIcon(icon: icon),
              onChanged: (value) => _setFlag(key, value),
            ),
          ],
        ),
        SettingsNote(text: infoKey),
      ],
    );
  }
}
