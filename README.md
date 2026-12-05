# MacGlass

**A macOS-inspired KDE Plasma desktop for Arch-based Linux.**

MacGlass combines translucent windows, a menu bar, a floating dock, and desktop widgets into an
installable Plasma 6 setup. Its interactive installer backs up the files it changes; the uninstaller
can restore a chosen backup.

Built for **Wayland** and Arch-based distributions such as CachyOS, Arch Linux, EndeavourOS, and
Garuda. Developed and tested on CachyOS with Plasma 6 and NVIDIA graphics.

## What you get

- **A glass desktop:** Klassy window decorations, patched Darkly application styling, a Plasma theme,
  WhiteSur-based icons, rounded corners, and KWin blur.
- **A macOS-style menu bar:** app name and global menu, Control Center, and a clock that opens the
  notification history and calendar.
- **A floating dock:** patched Krema with parabolic zoom, configurable hiding, and a Downloads stack
  with Fan, Grid, and List views.
- **The Alley desktop column:** clock, weather and forecast, a read-only calendar agenda, system
  gauges, and media controls. Choose its monitor and position, or skip it.
- **Finder-style Dolphin and Quick Look:** press **Space** in Dolphin to preview supported files;
  **Ctrl+Shift+Space** opens Dolphin's Selection Mode.
- **Desktop shortcuts:** **Alt+Space** opens KRunner; top corners open Overview and the bottom-right
  corner shows the desktop.

Your wallpaper, monitor configuration, and login screen are left as they are. Global menus work with
Qt/KDE applications; Firefox and GTK4/libadwaita applications do not export a traditional global menu.

## Requirements

- An Arch-based distribution with `pacman`.
- KDE Plasma 6 on Wayland, running as your normal user.
- Internet access and approximately 1 GB of free space for downloads and builds.
- Permission to use `sudo` for the package installation.

> [!IMPORTANT]
> The default installation performs a **full system upgrade** with `pacman -Syu --needed` and builds
> several packages locally. Review the installer prompts and pacman transaction before continuing.
> The uninstaller restores backed-up desktop files and settings; it does **not** undo system upgrades.

## Install

```bash
git clone https://github.com/K0sm/macglass-kde.git
cd macglass-kde
./install.sh
```

Follow the on-screen prompts to select the menu bar, dock, icons, and Alley widget. The installer
backs up affected configuration before applying changes and records its output under
`~/.local/share/macglass/logs/`. Log out and back in once after installation.

You can also open **Install MacGlass.desktop** from Dolphin. If KDE asks, review the launcher and
allow it to execute from your trusted clone. Enable **Properties → Permissions → Is executable**
if required.

### Common options

| Option | Effect |
|---|---|
| `--no-packages` | Skip pacman and package builds; required packages must already be installed. |
| `--keep-panels` | Keep existing panels instead of installing the MacGlass menu bar. |
| `--no-dock` | Skip the Krema dock. |
| `--dock=dodge` / `--dock=autohide` / `--dock=always` | Choose dock behaviour. |
| `--no-desk-widget` | Skip the Alley desktop column. |
| `--city=Taranto` | Select the widget's weather city. |
| `--desk-screens=main` / `all` / `1,3` | Choose the widget's monitors. |
| `--desk-pos=left` / `center` / `right` | Choose the widget's position. |
| `--glass` / `--no-glass` | Enable or disable liquid-glass app icons. |
| `--no-firefox` | Leave Firefox styling unchanged. |
| `--no-app-tweaks` | Skip the optional monochrome tray-icon changes. |
| `--modules` | Manage installed parts instead of performing a full installation. |
| `--yes` | Accept defaults and skip questions, **including system-upgrade confirmation**. |

Run `./install.sh --help` for all options. On an existing installation, running `./install.sh` also
offers the module manager, a reinstall/update, or removal.

## Configure the desktop column

Right-click the Alley column and choose **Configure** to change the weather city, calendar visibility,
and number of days shown. To move it or choose monitors later:

```bash
./install.sh --modules
# Select “Desk monitors/position”
```

### Calendar feeds

The agenda reads **read-only ICS feeds directly**; it does not need Thunderbird or Betterbird.

1. Obtain a subscription URL from your calendar provider.
   - **Google Calendar:** Calendar settings → your calendar → **Integrate calendar** → **Secret address in iCal format**.
   - **iCloud:** enable **Public Calendar** in the calendar's sharing options and copy the `webcal://` URL.
2. Right-click Alley → **Configure** → **Manage calendar feeds** → **Add a calendar**.
3. Enter a name and paste the HTTPS or `webcal://` feed URL.

Select an existing calendar in the manager to rename it, change its colour or URL, enable or disable
it, or remove it. Changes request an immediate refresh; the widget also refreshes every five minutes.
Feed errors are shown in the widget. The agenda does not edit events or authenticate with OAuth or
CalDAV.

> [!WARNING]
> A Google secret address or iCloud public-calendar link gives anyone with the URL read access to
> that calendar. Keep it private. URLs are stored unencrypted in
> `~/.config/macglass/calendar-feeds.json` (or `$XDG_CONFIG_HOME/macglass/calendar-feeds.json`) with
> user-only file permissions. The previous configuration is kept in `calendar-feeds.json.bak`.
> Removing a feed from Alley does not revoke the URL; revoke or regenerate it with the provider.

Weather is provided by Open-Meteo. If a request fails, the widget displays its status and retries.

## Manage or remove MacGlass

Use the module manager to change the dock, menu bar, desktop column, Firefox styling, or icon style
without reinstalling everything:

```bash
./install.sh --modules
```

For example:

```bash
./install.sh --modules --yes --dock=always
./install.sh --modules --yes --no-dock --menu-bar
./install.sh --modules --yes --desk-screens=main --desk-pos=right
```

To undo the setup:

```bash
./uninstall.sh
```

The uninstaller offers the newest backup by default and lets you select an older one. Setup backups
are stored under `~/.local/share/macglass/backups/`; each full installation creates a new backup.

## Customization

- **Icons:** launch **MacGlass Icon Style**, or run `macglass-glass on`, `off`, `toggle`, or `status`.
  Re-run `macglass-glass on` after installing new apps. Personal icons can be placed in
  `~/.local/share/macglass/icons/personal/` as `<icon-name>.png`; list names in `personal/no-glass.txt`
  to keep them unchanged.
- **Corner radius:** keep Klassy `WindowCornerRadius` and Darkly `CornerRadius` equal.
- **Transparency:** adjust Klassy `TitleBarOpacityActive/Inactive`, Darkly `MenuOpacity` and
  `DolphinSidebarOpacity`, and the KWin Blur effect in System Settings.
- **Keep an app opaque:** add it to Darkly `OpaqueApps` and the KWin rule
  *MacGlass: games and media stay fully opaque*.

## Troubleshooting and maintenance

**Package download returns 404:** a mirror may be out of sync. Update the clone and rerun the
installer. If it persists, refresh or select mirrors using your distribution's tools, successfully run
`sudo pacman -Syu`, then rerun the installer. Do not run `pacman -Sy` alone or bypass the failure
with `--no-packages`.

**Calendar feed returns an HTTP error:** check that the subscription URL is current and the calendar
is shared appropriately. For iCloud, confirm Public Calendar is enabled. Keep the URL private.

**A component disappears after a system update:** some components are built against specific Qt or
KWin versions. A login notification reports rebuilds when needed:

- Krema after a Qt minor update: `cd ~/.local/share/macglass/packages/krema && makepkg -si`
- Rounded corners for Steam after a KWin update:
  `cd ~/.local/share/macglass/packages/kwin-effect-rounded-corners-git && makepkg -si`
- Darkly or Klassy after a major Plasma update: run `makepkg -si` in its package directory.
- Downloads stack after a KDE Frameworks/Qt update:
  `~/.local/share/macglass/src/macglass-stack/build.sh`
- Control Center after a KDE Store update overwrites its patch: use the copy command in the login notification.

## Project layout and tests

| Path | Contents |
|---|---|
| `install.sh`, `uninstall.sh`, `lib/` | Installer, uninstaller, and configuration helpers |
| `plasmoids/` | Menu-bar widgets, Control Center, and Alley desktop column |
| `packages/` | Pinned build recipes and patches |
| `themes/`, `icons/`, `config/` | Themes, icon assets, and application configuration |
| `stack/`, `apps/quicklook/` | Downloads stack and Quick Look |
| `tests/` | Installer and widget regression tests |

Run the tests with:

```bash
python3 -m unittest discover -s tests -v
```

Calendar tests require `python-recurring-ical-events`; the weather QML test also requires PyQt6 and
is skipped when it is unavailable.

## Credits and license

MacGlass builds on Klassy (paulmcauley), Darkly (Bali10050), Krema (bhyoo), WhiteSur and MacTahoe
(Vince Liuice), KDE Control Station (EliverLara), AppGrid (xarbit), and KDE-Rounded-Corners
(matinlotfali). See the individual components for their respective licenses.

MacGlass code and patches are licensed under [GPL-3.0-or-later](LICENSE).
