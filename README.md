# Advanced Digital Wellbeing for KDE Plasma 6

A privacy-first screen time and application usage widget built specifically for KDE Plasma 6. It shows how long you have been at the computer, which applications and categories you used, and lets you set a daily goal and timers with desktop notifications, and has a Pomodoro focus timer. Everything stays on your computer.

### Why this widget?
*   **100 % local:** No accounts, no network access, no telemetry. Your usage history never leaves your computer (see [Privacy](#-privacy)).
*   **Works on X11 and Wayland:** Usage is read from Plasma's own task manager, not from a background daemon or an X11-only tool.
*   **Full history, not just today:** A dashboard for today and reports by day, week, month and year, with drill-down from a year to a single hour.
*   **Limits that help:** A daily screen time goal and timers for single applications or whole categories, with KDE notifications and your own message texts.
*   **Focus timer:** A Pomodoro timer in its own **Focus** tab: focus sessions and breaks, with notifications, reminders and a short history. It keeps its own small database, never reads anything new about you, and can be turned off (see [Focus timer](#-focus-timer-pomodoro)).
*   **Light on the desktop:** The history is kept in a small SQLite database, only the changed day is written, and it does not bloat the Plasma configuration file (see [How it works](#️-how-it-works)).
* **Backups:** If you need to reinstall your system or want to use the widget on another system, you can back up your statistics. Simply export your current statistics and import them on the new system or after reinstalling to keep your usage history.
*   **Made for the panel:** Show screen time, goal, timers and your top applications right in the panel, in a single line or as rotating rows, with your own font and shadow.
*   **Customizable:** Add, remove and reorder the sections of the Dashboard and Reports, and choose smooth lines or bars for every graph.

## 📑 Table of Contents
- [⚙️ How it works](#️-how-it-works)
- [📦 Installation](#-installation)
  - [⚠️ Prerequisites & Dependencies](#️-prerequisites--dependencies)
  - [🛠 Manual Installation](#-manual-installation-development)
  - [🔄 Updating from 1.0.0](#-updating-from-100)
- [🖼️ Screenshots](#️-screenshots)
- [✨ Detailed Features](#-detailed-features)
  - [🍅 Focus timer (Pomodoro)](#-focus-timer-pomodoro)
- [🌐 Translation](#-translation)
- [🗂 Project structure](#-project-structure)
- [🐛 Bug Reports & Feedback](#-bug-reports--feedback)
- [🔒 Privacy](#-privacy)
- [❤️ Support](#-support-the-project)
- [📜 License](#-license)

---

# ⚙️ How it works

The widget needs no helper program and no background service. Everything runs inside `plasmashell`, once per second, and uses only what Plasma already provides.

| What | Where the information comes from |
|---|---|
| **Which application you are using** | Plasma's task manager model (`org.kde.taskmanager`, the same one the Task Manager widget uses). It works on X11 and Wayland. Only the application id, its name and its process id are read; **window titles are never read.** |
| **Which applications are counted** | Your choice in *Settings -> General -> Counting*: the application in front (default), every application with a visible window, the application in front plus any that is playing sound, or every open application, even minimized. |
| **Screen locked or not** | The screen locker's `org.freedesktop.ScreenSaver` D-Bus interface, polled with `busctl` (every 10 seconds by default, configurable). Time is not counted while the screen is locked. |
| **Applications that play sound** | `pactl list sink-inputs`, only when the counting mode "in front, and any playing sound" is selected. Works with PulseAudio and PipeWire. |
| **Screen off** | The gap between two ticks of the widget. When Plasma was not running (the computer was off or asleep, or the session was closed), that gap is recorded as *screen off*. Gaps that are too long are never credited to an application. |
| **Application categories** | The `Categories=` line of each application's `.desktop` file, looked up in the user's, the system's, Flatpak and Snap folders. An application with no launcher is shown as "Other". |
| **Installed applications** (for the timer's application picker) | The same `.desktop` files, read once with a shell command when the picker is first opened. Nothing about them is recorded. |
| **Notifications** | KDE's own notification system (`org.kde.notification`), shown when a timer or the goal is about to end and when its limit is reached. Each of these is sent once per day. The Focus timer sends its own notifications when a focus session or a break ends (see [Focus timer](#-focus-timer-pomodoro)). |
| **Where the data is kept** | The usage history is in an SQLite database (Qt's `QtQuick.LocalStorage`) in plasmashell's own data folder, on your computer. Timers, the goal and the settings are in the widget's Plasma configuration (see [What is stored on your computer](#what-is-stored-on-your-computer)). The focus sessions are in a second database of their own, `advanced-digital-wellbeing-focus`. |
| **Focus timer** | The widget's own once-a-second clock. It counts to a point in time (not ticks), so a sleeping computer or a restart of Plasma does not make it drift. The only other things it uses are the lock state and the application the tracker already reads (the latter only while application monitoring is on). |

**Storage:** Each day and each month is one row in the database, and only the days that changed (normally just today) are written, a few kilobytes every ten seconds, in a single transaction, so a crash cannot leave half a write behind. Versions up to 1.0.0 rewrote the whole recent history into `~/.config/plasma-org.kde.plasma.desktop-appletsrc` every few seconds, a file that also holds your panel and desktop layout. If the Qt module `QtQuick.LocalStorage` is missing, the widget still works and keeps the history in the configuration as before (see [History database](#-history-database)).

**History:** The last year is kept day by day, each day with its hourly split. Older days are folded into monthly totals, which are kept for as long as you choose (10 years by default, or forever, or a few months only). Everything older than that is deleted for good.

---

# 📦 Installation

## ⚠️ Prerequisites & Dependencies
The widget needs **KDE Plasma 6.0 or newer**. Everything it needs is part of a normal Plasma 6 desktop:

| Needed | Provided by |
|---|---|
| Task manager, Plasma5Support, Kirigami, KCMUtils, KNotifications, KIconThemes (QML modules) | Plasma 6 / KDE Frameworks 6 (installed with the desktop) |
| `busctl` (screen lock check) | `systemd` |
| `find`, `grep`, `awk`, `cut`, `head`, `base64` | coreutils and friends (installed on every distribution) |

A few things are **optional**: the widget starts without them and falls back to a simpler feature.

### 📈 Charts (Dashboard and Reports graphs)
*The graphs and donut charts are drawn with **Qt Graphs** (Qt 6.8 or newer). If it is not installed, **KDE Quick Charts** is used automatically, and if that is missing too, a plain built-in canvas takes over. You do not need to choose; one of the first two is enough for the best look.*

**Qt Graphs**

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | `qt6-qtgraphs` |
| **openSUSE** | `qt6-graphs-imports` |
| **Arch Linux** | `qt6-graphs` |
| **Debian / Kubuntu / KDE Neon** | `qml6-module-qtgraphs` |

**KDE Quick Charts (fallback)**

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | `kf6-kquickcharts` |
| **openSUSE** | `kf6-kquickcharts` |
| **Arch Linux** | `kquickcharts` |
| **Debian / Kubuntu / KDE Neon** | `libquickcharts1` |

### 🌫 Panel text shadow
*Needed only for the shadow or outline around the text in the panel (Qt 5 Compat graphical effects). Without it the text is drawn without a shadow.*

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | `qt6-qt5compat` |
| **openSUSE** | `qt6-qt5compat-imports` |
| **Arch Linux** | `qt6-5compat` |
| **Debian / Kubuntu / KDE Neon** | `qml6-module-qt5compat-graphicaleffects` |

### 🔊 Counting applications that play sound
*Needed only for the counting mode "The application in front, and any playing sound". It uses `pactl`, which also works on PipeWire desktops (through `pipewire-pulse`).*

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | `pulseaudio-utils` |
| **openSUSE** | `pulseaudio-utils` |
| **Arch Linux** | `libpulse` |
| **Debian / Kubuntu / KDE Neon** | `pulseaudio-utils` |

> Check with `command -v pactl busctl`.

### 🗄 History database
*The usage history is kept in an SQLite database through the Qt module `QtQuick.LocalStorage`. It is part of Qt Declarative, so it is normally installed with Plasma. Without it the widget falls back to the Plasma configuration file (as in 1.0.0) and the General settings show a warning. The Focus timer also needs it to keep its sessions; without it the timer still works, but forgets a running session when the shell restarts and keeps no history, and the Focus settings show a warning.*

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | part of Qt Declarative (`qt6-qtdeclarative`), installed with Plasma |
| **openSUSE** | part of the Qt 6 Declarative packages, installed with Plasma |
| **Arch Linux** | part of Qt Declarative (`qt6-declarative`), installed with Plasma |
| **Debian / Kubuntu / KDE Neon** | `qml6-module-qtquick-localstorage` |

> Check with `find /usr -type d -path '*qt6/qml/QtQuick/LocalStorage' 2>/dev/null`.

## 🛠 Manual Installation (Development)
Install from source:
```bash
git clone https://github.com/pnedyalkov91/advanced-digital-wellbeing.git && cd advanced-digital-wellbeing
kpackagetool6 --type Plasma/Applet --install .
```

To update an existing installation, use `--upgrade` instead of `--install`. If the widget does not pick up a change, clear the QML cache and restart the shell:
```bash
kpackagetool6 --type Plasma/Applet --upgrade .
rm -rf ~/.cache/plasmashell/qmlcache
systemctl --user restart plasma-plasmashell
```

Then right-click your Panel or Desktop, choose **Add Widgets…** and search for **Advanced Digital Wellbeing**.

To remove it again:
```bash
kpackagetool6 --type Plasma/Applet --remove org.kde.plasma.advanced-digital-wellbeing
```

## 🔄 Updating from 1.0.0
Version 1.0.0 kept the usage history in `~/.config/plasma-org.kde.plasma.desktop-appletsrc`. Newer versions keep it in a [database](#-history-database) instead. There is nothing to do: **the first time the new version starts, the old history is moved into the database automatically**, and only after the database has been written and counted is it removed from the configuration file. Your timers, goal and settings stay where they were.

- The old copy is only removed once the database holds the same number of days and months. If that is not the case, the history stays in the configuration file and the move is tried again at the next start. Moving it twice changes nothing.
- If you want to be extra careful, use **Settings -> General -> Backup -> Export** with 1.0.0 before you update.
- If the Qt module `QtQuick.LocalStorage` is not installed, the widget keeps working exactly as 1.0.0 did and tells you in the General settings.
- Going back to 1.0.0 after the move starts a new, empty history there (the history stays in the database). Use Export in the new version first if you want to import it into 1.0.0.
- All instances of the widget (for example one on each panel) now share one history. Before, every instance had its own.

---

# 🖼️ Screenshots

> Screenshots will be added here soon.

### Panel
| One line | Multiline (rotating rows) | System tray |
|:---:|:---:|:---:|
| <img src="screenshots/panel/one-line.png" width="300" alt="One line panel"> | <img src="screenshots/panel/multiline.png" width="300" alt="Multiline panel"> | <img src="screenshots/panel/system-tray.png" width="300" alt="System tray"> |
| Screen time, goal, timers and top applications in a row | Several pieces of information that take turns | Icon and tooltip in the system tray |

### Dashboard
| Today | Edit mode | Calendar |
|:---:|:---:|:---:|
| <img src="screenshots/dashboard/today.png" width="400" alt="Dashboard"> | <img src="screenshots/dashboard/edit-mode.png" width="400" alt="Dashboard edit mode"> | <img src="screenshots/dashboard/calendar.png" width="400" alt="Dashboard calendar"> |
| Screen today, goal, timers, categories and applications | Move, remove and add sections, choose lines or bars | A donut on every day of the month |

### Reports
| Day | Week | Month | Year |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/reports/day.png" width="300" alt="Day report"> | <img src="screenshots/reports/week.png" width="300" alt="Week report"> | <img src="screenshots/reports/month.png" width="300" alt="Month report"> | <img src="screenshots/reports/year.png" width="300" alt="Year report"> |
| Hour by hour | Day by day | By day or by week | By month or by week |

### Goal, timers and notifications
| Screen goal and timers | Timer editor | Notifications |
|:---:|:---:|:---:|
| <img src="screenshots/timers/goal-and-timers.png" width="400" alt="Goal and timers"> | <img src="screenshots/timers/editor.png" width="400" alt="Timer editor"> | <img src="screenshots/notifications/notifications.png" width="400" alt="Notifications"> |
| Progress of the daily goal and every timer | Daily amount or schedule, application or category | KDE notifications with your own texts |

### Settings
| General | Appearance | Notifications | Timers |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/settings/general.png" width="300" alt="General settings"> | <img src="screenshots/settings/appearance.png" width="300" alt="Appearance settings"> | <img src="screenshots/settings/notifications.png" width="300" alt="Notification settings"> | <img src="screenshots/settings/timers.png" width="300" alt="Timer settings"> |

---

# ✨ Detailed Features

### 🖥 Screen time
- **Screen state:** The time the screen was **on**, **locked** and **off**, each with its share of the day, as a proportion bar.
- **Per-hour detail:** See at which hours of the day the computer was used. Graphs show all hours, all weeks of the year and all months.
- **Lock aware:** Counting pauses while the screen is locked; a lock icon in the popup tells you so (optional).

### 📊 Applications and categories
- **Applications:** A donut chart, the most used applications (the first five, with a *Load more* button) and a graph of the usage over the period. Application icons come from the launcher's icon, with your icon theme.
- **Categories:** Internet, Multimedia, Development, Games, Graphics, Office, System, Utilities, Education, Science and Other, worked out from each application's `.desktop` file. Each category card lists the applications that make it up.
- **Counting modes:** The application in front, every application with a visible window, the application in front plus any playing sound, or every open application.
- **Excluded applications:** Pick applications that are not monitored at all. The windows of the desktop itself (Plasma shell, KRunner, the lock screen and logout greeter) are always left out.
- **Choose what is recorded:** Screen time, applications and categories can each be turned off. What is off is no longer recorded, and its sections are hidden.

### 🧭 Dashboard
- **Screen today, Screen goal, Timers, Focus, Categories, Top applications and a Calendar** on one page. The *Focus* section shows the phase, today's finished sessions and time focused, a Start / Pause / Resume button, and a link to the Focus tab.
- **Calendar:** One month at a time, with a small donut on every day (that day's applications in their colors). Click a day to open its report.
- **Edit mode:** Use the pencil in the popup header to **move**, **remove** and **add back** sections, and to choose for every graph whether it is drawn as **smooth lines** or **rounded bars**.

### 📈 Reports
- **Periods:** Day, week, month and year, with previous / next buttons and a calendar to jump to any day.
- **Switch the view:** Month by day or by week, year by month or by week.
- **Drill-down:** Click a bar to open it: year -> month -> week -> day -> hour.
- **Interactive graphs:** A hover cursor with a badge that lists the values of the slot under the pointer; the donut, the list and the graph highlight the same item. Bars are stacked, with rounded ends, a dashed average line and the current bar emphasized.
- **Same sections as the Dashboard:** Screen, most used categories and most used applications, and you can edit the page in the same way.
- **Focus:** A *Focus* section shows the time focused, the number of sessions and the share that were finished, and the applications used most while focusing. It only appears when the shown period has sessions.

### 🎯 Screen goal and timers
- **Daily screen goal:** Either an amount of screen time per day, or a **schedule** (days of the week with a start and end time).
- **Timers:** A daily limit for any **application** or **category**, either an amount of time per day or a schedule, each with a progress bar.
- **Notifications:** A warning a few minutes before a limit or end time (you choose how many, or none) and one when it is reached. Every notification is sent once per day and can be turned on or off on its own.
- **Your own messages:** Change the title and text of every notification; a message left empty keeps following the language of your desktop.

### 🍅 Focus timer (Pomodoro)
A Pomodoro timer in the third tab of the popup (**Dashboard | Reports | Focus**). It only keeps time and tells you: it does not block applications or websites and does not close anything. It is on by default and can be turned off in *Settings -> Focus*, which also hides the tab, its sections and its panel item.

- **Phases:** Focus session, short break and, after every few sessions, a long break. Defaults: 25 / 5 / 15 minutes, a long break after 4 sessions (all changeable; a change applies from the next phase).
- **The Focus tab:** A progress ring with the time left, **Start / Pause / Resume / Stop** and **Skip break** buttons, dots that show where you are in the cycle, today's sessions and time focused, and the latest sessions. Sub-tabs inside the Focus tab are hidden while there is only one (the Timer).
- **Notifications:** One when a focus session ends and one when a break ends, each with action buttons (*Start break* / *Skip break*, *Start focus*) where your desktop shows them. Both can be turned off, and their texts changed, in *Settings -> Notifications*.
- **Reminders:** When a phase has ended and the next one does not start by itself, you are reminded every few minutes (5 by default), at most three times. Set the interval to 0 for no reminders.
- **Automatic phases:** Optionally start breaks, and the next focus session, by themselves.
- **Screen lock:** A running focus session pauses while the screen is locked (optional), and resumes when you unlock it. Breaks keep running.
- **Sleep and restarts:** A running phase survives a restart of Plasma. While the computer sleeps, a running focus session waits (that time is not focus time), while a break keeps counting, because sleeping through a break is resting. If you were away for over an hour, the focus session is closed at the last moment the widget was running and recorded as not finished. A phase that ended long ago does not send a late notification.
- **Several widgets:** If the widget is on more than one panel, they follow the same timer, and a phase ending sends one notification, not one per widget.
- **Everywhere you want it:** An optional **panel item** (off by default) with the phase and the time left, a **Focus** group in the tooltip, and entries in the right-click menu to show the tab, start / pause / resume, stop, and skip a break.
- **Privacy:** See [Privacy](#-privacy). In short: a database of its own, only the start, end, length and outcome of a session and, if application monitoring is on, its five most used applications. Nothing is sent anywhere.

### 🧩 Panel and tooltip
- **Panel items:** Screen time, goal, timers, top applications, top categories and the focus timer, each turned on or off, **reordered by drag and drop**, with an optional icon and label, and a count where it lists several entries. Goal and timers can show the time used or the time left.
- **Layouts:** *One line*, or *Multiline* with several rows that take turns (as many rows as fit the panel, or a number you choose).
- **Panel font:** System font or your own: family, size, bold, italic, color, and a shadow or outline with its own color, intensity, radius and offset.
- **System tray:** Works in the system tray, where the tray decides the icon size.
- **Tooltip:** A tooltip of its own over the icon, with today's screen time, the screen state, the goal, the timers, the focus timer and the top applications, each of which can be turned off.

### 🎨 Customization
- **Date, time and duration formats:** Choose how dates, times and lengths of time are written everywhere.
- **Colors:** Colors for screen on / locked / off, for every application (or "Automatic") and for every category.
- **Popup:** Default tab, size, which header buttons are shown, and how many applications are shown first.
- **Translatable:** All texts go through KDE's `i18n`.

### 💾 Backup
- **Export and import:** Save the history, timers, goal and settings (including the Focus settings, but **not** the recorded focus sessions) as one JSON file (*Settings -> General -> Backup*), so nothing is lost on a reinstall or a new computer. The file has the same format as always, so exports from 1.0.0 can be imported.
- **Delete all history:** The same page can erase the recorded usage history (timers, goal and settings are kept). Focus sessions are deleted separately, in *Settings -> Focus -> Delete focus history*.

---

## 🌐 Translation
Translations are welcome! If you would like to help translate the widget into your language, please follow the instructions below.

1. Download the translation template:

https://github.com/pnedyalkov91/advanced-digital-wellbeing/blob/main/translation/template.pot

2. Rename the file using your locale code. You can find a list of locale codes here:

https://help.sap.com/docs/SAP_BUSINESSOBJECTS_BUSINESS_INTELLIGENCE_PLATFORM/09382741061c40a989fae01e61d54202/46758c5e6e041014910aba7db0e91070.html

For example:
```
pt_BR.po
de_DE.po
fr_FR.po
ru_RU.po
```

3. Open the `.po` file in a translation editor such as:

- Poedit
- Lokalize (KDE)
- Kate / Kwrite
- VS Code

4. Translate all strings by filling the `msgstr ""` fields.

Example:

```po
msgid "Configure icon…"
msgstr "Configurar ícone…"
```

5. When the translation is ready:

- open a **GitHub Issue** and attach the `.po` file (you may need to compress it as `.zip` because GitHub blocks `.po` attachments).

You can check the current translation coverage in translation-status.md.

### Translators
- Czech (cs_CZ / cs) - [maty5302](https://github.com/maty5302)


---

# 🗂 Project structure

```
.
├── LICENSE                      GNU General Public License v3
├── README.md
├── metadata.json                Plasma applet metadata
└── contents
    ├── config
    │   ├── config.qml           Settings pages (categories)
    │   └── main.xml             Settings keys and their defaults (KConfigXT)
    └── ui
        ├── main.qml             The widget: wires tracker, store, timers and views
        ├── panel/               The widget in the panel / tray and its tooltip
        ├── popup/               The popup: Dashboard, Reports and Focus tabs
        ├── components/
        │   ├── core/            Usage tracker, store, SQLite backend, timer engine, category lookup,
        │   │                    focus timer (FocusEngine), its database (FocusBackend) and notifier
        │   ├── format/          Translated names and texts (durations, schedules, categories)
        │   ├── charts/          Donut charts and line / bar graphs, each with a
        │   │   ├── pie/         Qt Graphs, KDE Quick Charts and Canvas backend
        │   │   └── lines/
        │   ├── focus/           The progress ring and the timer page of the Focus tab
        │   ├── sections/        Dashboard and Reports sections (groups, goal, timers, focus, calendar)
        │   └── widgets/         Small reusable controls (tab bar, pickers, editors)
        ├── config/              Settings pages
        │   ├── tabs/            Tabs of the Appearance page
        │   ├── controls/        Form building blocks (grid, rows, switches, color fields)
        │   ├── editors/         Panel items, notification messages, application colors
        │   └── backup/          Export and import
        ├── look/                Shared formats and colors (singleton)
        └── js/                  Pure JavaScript libraries (usage maths, database SQL, layout, panel, transfer,
                                 focus timer rules in focus.js and focus database SQL in focusdb.js…)
```

---

## 🐛 Bug Reports & Feedback
If you encounter any issues or have suggestions, please open a GitHub Issue. Please include your distribution, Plasma version, Qt version and the counting mode you were using.

---

## 🔒 Privacy

Advanced Digital Wellbeing has no accounts, no analytics, no telemetry and no tracking, and it has **no server of its own and does not use the network at all**. It contains no code that makes a web request, so nothing about you, your applications or your habits is sent anywhere.

### What it looks at
- **The applications you use**, to count their time: their application id, name and process id, from Plasma's task manager.
- **Whether the screen is locked**, and, in one counting mode, **which applications are playing sound**.
- **The `.desktop` launcher files** installed on your computer, to find an application's category, icon and name.

- **For the Focus timer:** nothing beyond that. It uses the lock state and, only while application monitoring is on, the application that is already being tracked.

It does **not** read window titles, documents, web addresses, keystrokes, screen contents or your personal files, and it does not use your camera, microphone or contacts.

### What runs on your computer
To get the information above the widget runs a few short, fixed shell commands through Plasma's own executable data engine: `busctl` (lock state), `pactl` (sound, only in that mode), and `find`, `grep` and `awk` on `.desktop` files. Application ids are checked against a strict pattern before they are used in a command. The backup export and import also go through the shell, with the text sent as base64, so nothing in it can be taken for a command.

### What is stored on your computer
- **Your usage history** in an SQLite database in plasmashell's QML offline storage, normally `~/.local/share/plasmashell/QML/OfflineStorage/Databases/` (the file name is derived from the database name `advanced-digital-wellbeing`; `grep -rl advanced-digital-wellbeing ~/.local/share --include='*.ini'` finds it). The database is not encrypted, so anyone who can read your home folder can read your history. Applications you exclude are not recorded at all.
- **Your focus sessions** in a second SQLite database next to the first, named `advanced-digital-wellbeing-focus`. For each session it holds the start, the end, how long it ran and whether it was finished or stopped early. If application monitoring is on (*Settings -> General*), the five applications used most during the session are stored as well; excluded applications are never stored, and with monitoring off no application is stored. It also holds the state of the timer that is running now (the phase and when it ends), so a restart of Plasma does not lose it. It is not encrypted either. Sessions are deleted after the time set for the usage history (*Keep history for*), or at any time with *Settings -> Focus -> Delete focus history*. Without the Qt module `QtQuick.LocalStorage`, no sessions are kept.
- **Your timers, goal and settings** in the widget's Plasma configuration (`~/.config/plasma-org.kde.plasma.desktop-appletsrc`), a plain text file like the settings of every Plasma widget. Without the Qt module `QtQuick.LocalStorage` the usage history is also kept there, and so is history recorded by version 1.0.0 or earlier until it has been moved to the database.
- **Backup files** only if you export one, in the place you choose.
- The retention you set decides how long monthly totals are kept; older data is deleted for good (*Settings -> General -> History*).

To erase the history, use **Settings -> General -> Backup -> Delete all history**. Removing the widget from your panel or desktop does **not** delete the database, so a widget you add later picks the history up again; to remove it completely, delete the database files found with the command above (and the widget's entries from the configuration file). The same goes for the focus database: it is found with the command above too (`advanced-digital-wellbeing-focus`), and *Delete focus history* empties it without removing the widget.

### What the widget does not do
It does not collect personal data, use cookies, contact any server, or send anything to the developer. The widget is open source, so you can verify all of the above in the code.

---
## ❤️ Support the project

Advanced Digital Wellbeing is developed in my free time. Thank you to everyone who has supported this project so far! I really appreciate it!

If you enjoy using it, you can support the project:

- Buy Me a Coffee: https://buymeacoffee.com/petarnedyaq
- Liberapay: https://liberapay.com/pnedyalkov
- PayPal: https://paypal.me/pnedyalkov91
- Revolut: https://revolut.me/petarnedyalkov91

---

## 📜 License

This project is licensed under the **GNU General Public License v3.0 or later** (`GPL-3.0-or-later`). See the [LICENSE](LICENSE) file for the full text.

