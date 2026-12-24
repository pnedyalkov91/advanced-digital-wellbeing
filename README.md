# Advanced Digital Wellbeing for KDE Plasma 6

A privacy-first screen time and application usage widget built specifically for KDE Plasma 6. It shows how long you have been at the computer, which applications and categories you used, and lets you set a daily goal and timers with desktop notifications, and has a Pomodoro focus timer with a small to-do list and a playlist of your own calming music. Everything stays on your computer.

### Why this widget?
*   **100 % local:** No accounts, no telemetry, and no network access of its own. The only thing that can touch the network is an internet radio address that **you** add to the music list and play, and that is off until you allow it. Your usage history never leaves your computer (see [Privacy](#-privacy)).
*   **Works on X11 and Wayland:** Usage is read from Plasma's own task manager, not from a background daemon or an X11-only tool.
*   **Full history, not just today:** A dashboard for today and reports by day, week, month and year, with drill-down from a year to a single hour.
*   **Limits that help:** A daily screen time goal and timers for single applications or whole categories, with KDE notifications and your own message texts.
*   **Focus timer:** A Pomodoro timer in its own **Focus** tab: focus sessions and breaks, with notifications, reminders and a short history. It also has a task list (that can read the to-dos of calendar files), a music player for your own files and an optional Do Not Disturb. It keeps its own small database, never reads anything new about you, and can be turned off (see [Focus timer](#-focus-timer-pomodoro)).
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
  - [✅ Tasks](#-tasks)
    - [📅 Tasks from calendar files](#-tasks-from-calendar-files-experimental)
  - [🎧 Sounds: alarms and music](#-sounds-alarms-and-music)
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

### 🎧 Alarms and music in the Focus tab
*Needed only for the alarm sounds and the music. Without the Qt Multimedia module there is simply no sound (the settings say so) and everything else works as usual; without `QtQuick.Dialogs` you cannot browse for files of your own (an internet address can still be added).*

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | `qt6-qtmultimedia` (the dialogs are part of `qt6-qtdeclarative`) |
| **Arch Linux** | `qt6-multimedia` and a backend such as `qt6-multimedia-ffmpeg` |
| **Debian / Kubuntu / KDE Neon** | `qml6-module-qtmultimedia` and `qml6-module-qtquick-dialogs` |
| **openSUSE** | the Qt 6 Multimedia packages (`qt6-multimedia-imports`) |

> Package names differ between releases; the module you need is `QtMultimedia`. Plasma desktops normally have it already.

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

- **Phases:** Focus session, short break and, after every few sessions, a long break. Defaults: 25 / 5 / 15 minutes, a long break after 4 sessions (all changeable in *Settings -> Focus*; a change applies from the next phase). A long break, also one you choose yourself, ends the cycle.
- **Choosing in the tab:** Three tabs above the ring, **Focus | Short break | Long break**, choose what Start begins, and the minutes are set **in the ring**: **−** and **+** buttons on both sides of the time (hold to repeat), or the **mouse wheel / touchpad scroll** over the ring (1 minute a step, 5 with Shift held). They are there before a phase starts and set that one phase only; the lengths in the settings are not changed, and a small *Only for this one* line with an undo button goes back to them. While a phase runs or is paused the tabs and the buttons are locked.
- **The Focus tab:** A progress ring with the time left, **Start / Pause / Resume / Stop** and **Skip break** buttons, dots that show where you are in the cycle, today's sessions and time focused, and the latest sessions. The sub-tabs *Timer* and *Tasks* are above it (*Tasks* is left out when turned off in the settings). A small **Play music** button under the dots starts and pauses the music (see below); the latest sessions show their time, length and, when a task was chosen, its name.
- **Notifications:** One when a focus session ends and one when a break ends, each with action buttons (*Start break* / *Skip break*, *Start focus*) where your desktop shows them. Both can be turned off, and their texts changed, in *Settings -> Notifications*.
- **Reminders:** When a phase has ended and the next one does not start by itself, you are reminded every few minutes (5 by default), at most three times. Set the interval to 0 for no reminders.
- **Automatic phases:** Optionally start breaks, and the next focus session, by themselves.
- **Screen lock:** A running focus session pauses while the screen is locked (optional), and resumes when you unlock it. Breaks keep running.
- **Do Not Disturb (optional, off by default):** *Settings -> Focus -> Do Not Disturb -> Hold back notifications while a focus session runs* switches Plasma's own Do Not Disturb on when a session starts and off when it is paused, stopped or over, so other applications stay quiet while you work. It is set *until a few seconds before the planned end* of the session, so the widget's own "session finished" message is shown and it ends by itself even if Plasma is restarted. If Do Not Disturb is already on (by you, a schedule or an application) nothing is changed, and if you switch it off yourself during a session it stays off. Notifications that arrive meanwhile are kept in the notification history. It uses Plasma's `org.kde.notificationmanager` module; where that is missing the option does nothing and the settings page says so. Several widgets: the one that started a session is the one that switches it off, otherwise it ends at the planned end.
- **Sleep and restarts:** A running phase survives a restart of Plasma. While the computer sleeps, a running focus session waits (that time is not focus time), while a break keeps counting, because sleeping through a break is resting. If you were away for over an hour, the focus session is closed at the last moment the widget was running and recorded as not finished. A phase that ended long ago does not send a late notification.
- **Several widgets:** If the widget is on more than one panel, they follow the same timer, and a phase ending sends one notification, not one per widget.
- **Everywhere you want it:** An optional **panel item** (off by default) with the phase and the time left, a **Focus** group in the tooltip, and entries in the right-click menu to show the tab, start / pause / resume, stop, and skip a break.
- **Privacy:** See [Privacy](#-privacy). In short: a database of its own, only the start, end, length and outcome of a session and, if application monitoring is on, its five most used applications. Nothing is sent anywhere.

### ✅ Tasks
A short to-do list of your own in the **Tasks** sub-tab of the Focus tab. It is kept on your computer, in the focus database, and does not connect to any other task manager (no Akonadi, no Zanshin, no online service). The only link is the optional, read-only import of `.ics` files described below.

- **The list:** Add a task, tick it when it is done, change its title (double-click it or use the pencil) or delete it. Done tasks move to a *Done* list, with *Clear done*. Up to 200 tasks, 120 characters each.
- **Focus on it:** Choose a task with *Focus on it* (or in the **Task** box of the Timer page) and the focus sessions are counted for it: each task shows how many sessions and how much time went into it, and the latest sessions show their task. A task you finish during a session still gets that session, then the choice ends.
- **Dashboard:** The Focus section shows the chosen task.
- **Off switch:** *Settings -> Focus -> Tasks* hides the sub-tab; the tasks are kept.
- **Not included:** Reordering, due dates, tags and synchronisation with other applications (except the read-only import below).

#### 📅 Tasks from calendar files (experimental)
Optional and **off by default**. The widget cannot read Akonadi's database or Zanshin directly (a Plasma widget has no access to them), but it can read the to-dos of **iCalendar files (`.ics`)**: the file of an Akonadi "iCal" calendar resource, a folder of `.ics` files, or an export from Thunderbird, Nextcloud and similar.

- **Setting it up:** *Settings -> Focus -> Tasks from calendar files*: turn it on, then add a file or a folder (type the path, *Choose a file...*, *Choose a folder...*, or *Look for calendar files*, which lists the `.ics` files found in `.local/share`, Documents, Downloads and Calendars of your home folder, up to four levels down). A folder is searched three levels down, up to 200 files. At most 10 files or folders.
- **Importing:** The Tasks sub-tab then has an *Import from calendar files* button, and the result is shown (files read, new tasks, anything not found). Optionally the files are read again every so many minutes (default: only on request).
- **What it does:** Every open to-do (`VTODO`) that is not a task yet becomes a task, marked "From a calendar file". A to-do that is finished in the file (status completed or cancelled, a completed time or 100 %) is marked done here. A new title in the file is taken over, unless you renamed the task yourself. A task that you finish here stays finished.
- **Read-only:** Nothing is ever written to the files, and finishing a task here does not finish the to-do in your calendar. Deleting a task here means it is not brought back by the next import (until you use *Delete all tasks*).
- **What is kept:** Only the UID, the title and the state of each to-do. Notes, due dates, people and alarms are not kept. The paths are kept in the widget's settings and are **not** part of the backup.
- **Limits:** Files are read up to 1 MB each. Recurring to-dos count once. No tags, no due dates, no write-back, and no support for CalDAV addresses: export or sync the calendar to a file first (for example with `vdirsyncer`).
- **Not verified on every set-up:** Akonadi keeps the file of a calendar resource where the resource's settings say (see KOrganizer's calendar settings); calendars that Akonadi stores only inside its own database cannot be read.

### 🎧 Sounds: alarms and music
Everything about sound is set in **Settings -> Focus** (there is no Sounds tab in the popup).

- **Alarm sounds:** When a focus session or a break ends **by itself**, a short sound plays (at most 15 seconds; not when you stop or skip). On by default: a soft bell for the end of a focus session and a chime for the end of a break. For each you can choose **Soft bell, Chime, Digital beeps, Alarm clock, None**, or **Choose a file...** for a sound of your own (played from where it is, never copied). There is a play button to hear a choice, and a volume slider. Only the widget that ends the phase plays it.
- **Music that comes with the widget:** Four calm loops, **Soft rain, Calm pads, Music box, Ocean waves** (0.2 to 0.3 MB each, Ogg Vorbis), in the widget's `sounds` folder. Nothing is downloaded.
- **Where the sounds come from:** They were **synthesised for this widget** by the script `sounds/generate_sounds.py` (no recordings, no samples of other people's work) and are released under **CC0 1.0** (public domain), so they are free to use, change and ship. Together all eight files take about 1.1 MB. *They were generated without being listened to, so judge them by ear and tell me what to change; the script makes it easy to retune them.*
- **Your own files:** *Add files...* in the music list lets you pick several audio files (MP3, Ogg, FLAC, WAV, M4A and everything else Qt Multimedia can play). They stay where they are; the widget only remembers where. Rename or remove an entry in the list (up to 50 of your own; removing never touches the file). The sounds that come with the widget cannot be removed.
- **What plays:** Choose one sound (it repeats) or *The whole list, one after the other* in *Play*.
- **Starting it:** Nothing plays until you press **Play music** on the Timer page or, with *Play while I focus*, start a focus session: the music then starts with the session and pauses when it is paused, stopped, interrupted by the screen lock, or a break begins. Music you started yourself is never stopped by the timer, and the option never starts music at the end of a break.
- **Internet addresses (optional):** An address of a stream or audio file (`http://` or `https://`) can be added too. This is **off by default**: switch on *Settings -> Focus -> Music -> Internet addresses* first. See [Privacy](#-privacy).
- **Off switches:** *Alarm* and *Music* each have their own switch. *Empty my list...* deletes the list of your own sounds (never the files).
- **Not included:** A search for music, equalizer, shuffle, and playing music of other programs.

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
- **Export and import:** Save the history, timers, goal and settings (including the Focus settings, but **not** the recorded focus sessions, the tasks or the list of sounds) as one JSON file (*Settings -> General -> Backup*), so nothing is lost on a reinstall or a new computer. The file has the same format as always, so exports from 1.0.0 can be imported.
- **Delete all history:** The same page can erase the recorded usage history (timers, goal and settings are kept). Focus sessions, tasks and the list of sounds are deleted separately, in *Settings -> Focus*.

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
    ├── sounds/              Alarm sounds and calm music (CC0, made by generate_sounds.py)
    └── ui
        ├── main.qml             The widget: wires tracker, store, timers and views
        ├── panel/               The widget in the panel / tray and its tooltip
        ├── popup/               The popup: Dashboard, Reports and Focus tabs
        ├── components/
        │   ├── core/            Usage tracker, store, SQLite backend, timer engine, category lookup,
        │   │                    focus timer (FocusEngine), its database (FocusBackend), notifier,
        │   │                    the music player and the alarm (FocusSounds, FocusPlayer, FocusAlarm, FocusSoundCatalog),
        │   │                    the calendar import (FocusCalendar) and Do Not Disturb (FocusQuiet, FocusDnd)
        │   ├── format/          Translated names and texts (durations, schedules, categories)
        │   ├── charts/          Donut charts and line / bar graphs, each with a
        │   │   ├── pie/         Qt Graphs, KDE Quick Charts and Canvas backend
        │   │   └── lines/
        │   ├── focus/           The progress ring, the timer and tasks pages (with a row for each task) of the Focus tab
        │   ├── sections/        Dashboard and Reports sections (groups, goal, timers, focus, calendar)
        │   └── widgets/         Small reusable controls (tab bar, pickers, editors)
        ├── config/              Settings pages
        │   ├── tabs/            Tabs of the Appearance page
        │   ├── controls/        Form building blocks (grid, rows, switches, color fields)
        │   ├── editors/         Panel items, notification messages, application colors
        │   └── backup/          Export and import
        ├── look/                Shared formats and colors (singleton)
        └── js/                  Pure JavaScript libraries (usage maths, database SQL, layout, panel, transfer,
                                 focus timer rules in focus.js, focus database SQL in focusdb.js, iCalendar reading in ical.js…)
```

---

## 🐛 Bug Reports & Feedback
If you encounter any issues or have suggestions, please open a GitHub Issue. Please include your distribution, Plasma version, Qt version and the counting mode you were using.

---

## 🔒 Privacy

Advanced Digital Wellbeing has no accounts, no analytics, no telemetry and no tracking, and it has **no server of its own**. It makes no web requests of its own and sends nothing about you, your applications or your habits anywhere. The one exception is under your control: if you switch on *Internet addresses* in the music settings (off by default) and play an address that you added to the music list, your computer connects to that server to fetch the audio, as any music player would (see below).

### What it looks at
- **The applications you use**, to count their time: their application id, name and process id, from Plasma's task manager.
- **Whether the screen is locked**, and, in one counting mode, **which applications are playing sound**.
- **The `.desktop` launcher files** installed on your computer, to find an application's category, icon and name.

- **For the Focus timer:** nothing beyond that. It uses the lock state and, only while application monitoring is on, the application that is already being tracked.
- **For the alarm and the music:** only the sound files that come with the widget, the audio files you choose, when they are played (they are read by Qt Multimedia like any player does), and the internet addresses you add.
- **For the calendar import (off by default):** only the `.ics` files and folders you add, and only when you press *Import* (or at the interval you set). Of each to-do the UID, the title and whether it is finished are read; the rest of the file is dropped at once.
- **For Do Not Disturb (off by default):** Plasma's own Do Not Disturb setting: it is set during a focus session and taken back afterwards. Nothing about it is stored by the widget.

It does **not** read window titles, documents, web addresses, keystrokes, screen contents or your personal files (the only files it opens are the audio files you play as alarm or music, and the calendar files you add to the optional task import), and it does not use your camera, microphone or contacts.

### What runs on your computer
To get the information above the widget runs a few short, fixed shell commands through Plasma's own executable data engine: `busctl` (lock state), `pactl` (sound, only in that mode), and `find`, `grep` and `awk` on `.desktop` files. With the optional calendar import also `find`, `head` and `base64` on the calendar files and folders you added, and with *Look for calendar files* a `find` for `.ics` files; they only read. Application ids are checked against a strict pattern before they are used in a command. The backup export and import also go through the shell, with the text sent as base64, so nothing in it can be taken for a command.

### What is stored on your computer
- **Your usage history** in an SQLite database in plasmashell's QML offline storage, normally `~/.local/share/plasmashell/QML/OfflineStorage/Databases/` (the file name is derived from the database name `advanced-digital-wellbeing`; `grep -rl advanced-digital-wellbeing ~/.local/share --include='*.ini'` finds it). The database is not encrypted, so anyone who can read your home folder can read your history. Applications you exclude are not recorded at all.
- **Your focus sessions** in a second SQLite database next to the first, named `advanced-digital-wellbeing-focus`. For each session it holds the start, the end, how long it ran, whether it was finished or stopped early and which task it was for (only a number, never the title). If application monitoring is on (*Settings -> General*), the five applications used most during the session are stored as well; excluded applications are never stored, and with monitoring off no application is stored. It also holds **your tasks**, as you typed them, **your list of music** (the name you gave, and the location of the file or the internet address; never the audio itself; the choice of alarm sounds is a setting, not in the database), **the to-dos you imported** (as tasks, with the UID of the to-do in its file, and the UIDs of imported tasks that you deleted, so they are not imported again), and the state of the timer that is running now (the phase and when it ends), so a restart of Plasma does not lose it. It is not encrypted either. Sessions are deleted after the time set for the usage history (*Keep history for*), or at any time with *Settings -> Focus -> Delete focus history*. Tasks that have been done for longer than that are deleted too, your list of music can be emptied with *Empty my list*, and every task can be deleted at once with *Delete all tasks* (which also forgets which imported tasks you deleted); the title is then gone from everywhere, and the sessions that were for it stay without a task. Without the Qt module `QtQuick.LocalStorage`, no sessions are kept and the tasks, sounds and the calendar import cannot be used.
- **Your timers, goal and settings** in the widget's Plasma configuration (`~/.config/plasma-org.kde.plasma.desktop-appletsrc`), a plain text file like the settings of every Plasma widget. Without the Qt module `QtQuick.LocalStorage` the usage history is also kept there, and so is history recorded by version 1.0.0 or earlier until it has been moved to the database.
- **Backup files** only if you export one, in the place you choose.
- The retention you set decides how long monthly totals are kept; older data is deleted for good (*Settings -> General -> History*).

To erase the history, use **Settings -> General -> Backup -> Delete all history**. Removing the widget from your panel or desktop does **not** delete the database, so a widget you add later picks the history up again; to remove it completely, delete the database files found with the command above (and the widget's entries from the configuration file). The same goes for the focus database: it is found with the command above too (`advanced-digital-wellbeing-focus`), and *Delete focus history* empties it without removing the widget.

### The internet and the music
- **Off by default.** Without *Settings -> Focus -> Music -> Internet addresses*, an address cannot be added and one already in the list is not played.
- **Only what you add.** The widget never contacts a server that you did not type in yourself, and nothing is played, or fetched, until you press Play (or, with *Play while I focus*, start a focus session).
- **What the server learns.** Playing a stream tells its operator your IP address and that you are listening, the same as in any browser or player; the widget adds no identifier and sends no information about you or your work. A stream is played by Qt Multimedia, which may also send its usual request headers.
- **Turning it off** stops a stream that is playing at that moment.

### What the widget does not do
It does not collect personal data, use cookies, or send anything to the developer. It contacts no server except an internet address that you added to the music list and chose to play. The widget is open source, so you can verify all of the above in the code.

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

