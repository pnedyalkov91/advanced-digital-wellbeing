# Advanced Digital Wellbeing for KDE Plasma 6

A privacy-first screen time and application usage widget built specifically for KDE Plasma 6. It shows how long you have been at the computer, which applications and categories you used, and lets you set a daily goal and timers with desktop notifications, and has a focus timer (Pomodoro and Flowmodoro) with a small to-do list and a playlist for your own music. Everything stays on your computer.

### Why this widget?
*   **100 % local:** No accounts, no telemetry, and no network access of its own. The only thing that can touch the network is an internet radio address that **you** add to the music list and play, and that is off until you allow it. Your usage history never leaves your computer (see [Privacy](#-privacy)).
*   **Works on X11 and Wayland:** Usage is read from Plasma's own task manager, not from a background daemon or an X11-only tool.
*   **Full history, not just today:** A dashboard for today and reports by day, week, month and year, with drill-down from a year to a single hour.
*   **Limits that help:** A daily screen time goal and timers for single applications or whole categories, with KDE notifications and your own message texts.
*   **Focus timer:** A Pomodoro and Flowmodoro timer in its own **Focus** tab: focus sessions and breaks, with notifications, reminders and a short history. It also has a task list (that can show your KDE PIM tasks and the to-dos of calendar files), a music player for your own files and an optional Do Not Disturb. It keeps its own small database, never reads anything new about you, and can be turned off (see [Focus timer](#-focus-timer-pomodoro)).
*   **Light on the desktop:** The history is kept in a small SQLite database, only the changed day is written, and it does not bloat the Plasma configuration file (see [How it works](#️-how-it-works)).
* **Backups:** If you need to reinstall your system or want to use the widget on another system, you can back up your statistics. Simply export your current statistics and import them on the new system or after reinstalling to keep your usage history.
*   **Made for the panel:** Show screen time, goal, timers and your top applications right in the panel, in a single line or as rotating rows, with your own font and shadow.
*   **Customizable:** Add, remove and reorder the sections of the Dashboard and Reports, and choose smooth lines or bars for every graph.

## 📑 Table of Contents
- [⚙️ How it works](#️-how-it-works)
- [📦 Installation](#-installation)
  - [⚠️ Prerequisites & Dependencies](#️-prerequisites--dependencies)
  - [🛍 Install from KDE Store](#-install-from-kde-store-recommended)
  - [🛠 Manual Installation](#-manual-installation-development)
- [🖼️ Screenshots](#️-screenshots)
- [✨ Detailed Features](#-detailed-features)
  - [🍅 Focus timer (Pomodoro)](#-focus-timer-pomodoro)
  - [✅ Tasks](#-tasks)
    - [🗓 Tasks from KDE PIM (Akonadi)](#-tasks-from-kde-pim-akonadi)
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
| **Which applications are counted** | Your choice in *Settings -> General -> General -> Counting*: the application in front (default), every application with a visible window, the application in front plus any that is playing sound, or every open application, even minimized. |
| **Screen locked or not** | The screen locker's `org.freedesktop.ScreenSaver` D-Bus interface, polled with `busctl` (every 10 seconds by default, configurable). Time is not counted while the screen is locked. |
| **Applications that play sound** | `pactl list sink-inputs`, only when the counting mode "in front, and any playing sound" is selected. Works with PulseAudio and PipeWire. |
| **Screen off** | The gap between two ticks of the widget. When Plasma was not running (the computer was off or asleep, or the session was closed), that gap is recorded as *screen off*. Gaps that are too long are never credited to an application. |
| **Application categories** | The `Categories=` line of each application's `.desktop` file, looked up in the user's, the system's, Flatpak and Snap folders. An application with no launcher is shown as "Other". |
| **Installed applications** (for the timer's application picker) | The same `.desktop` files, read once with a shell command when the picker is first opened. Nothing about them is recorded. |
| **Notifications** | KDE's own notification system (`org.kde.notification`), shown when a timer or the goal is about to end and when its limit is reached. Each of these is sent once per day. The Focus timer sends its own notifications for the events of the timer (see [Focus timer](#-focus-timer-pomodoro)). |
| **Where the data is kept** | The usage history is in an SQLite database (Qt's `QtQuick.LocalStorage`) in plasmashell's own data folder, on your computer. Timers, the goal and the settings are in the widget's Plasma configuration, with a copy in a small database so that they survive removing the widget (see [What is stored on your computer](#what-is-stored-on-your-computer)). The focus sessions are in a second database of their own, `advanced-digital-wellbeing-focus`. |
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

### 🎧 Notification sounds and music
*Needed only for the notification sounds and the music. Without the Qt Multimedia module there is simply no sound (the settings say so) and everything else works as usual; without `QtQuick.Dialogs` you cannot browse for files of your own (an internet address can still be added).*

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | `qt6-qtmultimedia` (the dialogs are part of `qt6-qtdeclarative`) |
| **Arch Linux** | `qt6-multimedia` and a backend such as `qt6-multimedia-ffmpeg` |
| **Debian / Kubuntu / KDE Neon** | `qml6-module-qtmultimedia` and `qml6-module-qtquick-dialogs` |
| **openSUSE** | the Qt 6 Multimedia packages (`qt6-multimedia-imports`) |

> Package names differ between releases; the module you need is `QtMultimedia`. Plasma desktops normally have it already.

### 🗓 KDE PIM tasks
*Needed only for Tasks from KDE PIM: the command line client of the database your Akonadi uses. Usually that is SQLite, so `sqlite3`; with MariaDB or MySQL it is `mariadb` or `mysql`, with PostgreSQL `psql` (these two normally come with the server). No Python is needed.*

| Distribution | SQLite client |
|---|---|
| **Fedora / RHEL** | `sqlite` |
| **openSUSE** | `sqlite3` |
| **Arch Linux** | `sqlite` |
| **Debian / Kubuntu / KDE Neon** | `sqlite3` |

> Check with `command -v sqlite3`.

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
*The usage history is kept in an SQLite database through the Qt module `QtQuick.LocalStorage`. It is part of Qt Declarative, so it is normally installed with Plasma. Without it the widget falls back to the Plasma configuration file (as in 1.0.0) and *Settings -> General -> History and Backup* shows a warning. The Focus timer also needs it to keep its sessions; without it the timer still works, but forgets a running session when the shell restarts and keeps no history, and the Focus settings show a warning.*

| Distribution | Package Name |
|---|---|
| **Fedora / RHEL** | part of Qt Declarative (`qt6-qtdeclarative`), installed with Plasma |
| **openSUSE** | part of the Qt 6 Declarative packages, installed with Plasma |
| **Arch Linux** | part of Qt Declarative (`qt6-declarative`), installed with Plasma |
| **Debian / Kubuntu / KDE Neon** | `qml6-module-qtquick-localstorage` |

> Check with `find /usr -type d -path '*qt6/qml/QtQuick/LocalStorage' 2>/dev/null`.


## 🛍 Install from KDE Store (Recommended)
1. Right-click your Panel or Desktop.
2. Select **Add Widgets...** -> **Get New Widgets** -> **Download New Plasma Widgets**.
3. Search for **Advanced Digital Wellbeing**.
4. Click **Install**.

## 🛠 Manual Installation (Development)
Install from source:
```bash
git clone https://github.com/pnedyalkov91/advanced-digital-wellbeing.git && cd advanced-digital-wellbeing
kpackagetool6 --type Plasma/Applet --install .
```

To update an existing installation, use `--upgrade` instead of `--install`, and then **restart Plasma** (or log out and in). This matters: until the restart Plasma keeps running the version from before, while the settings window already shows the new pages, so a new setting can be switched but not saved. The settings pages warn about this and offer a *Restart Plasma* button. Clearing the QML cache as well avoids leftovers:
```bash
kpackagetool6 --type Plasma/Applet --upgrade .
rm -rf ~/.cache/plasmashell/qmlcache
systemctl --user restart plasma-plasmashell
```

Going **back** to an earlier build: a newer one may upgrade the focus database (due dates did), and an older widget then leaves it alone, so the focus history and tasks do not show until the newer build is installed again. Nothing is deleted.

Then right-click your Panel or Desktop, choose **Add Widgets…** and search for **Advanced Digital Wellbeing**.

To remove it again:
```bash
kpackagetool6 --type Plasma/Applet --remove org.kde.plasma.advanced-digital-wellbeing
```

---

# 🖼️ Screenshots

### Panel
| One line | Multiline | System tray | Focus timer in the panel |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/panel/one-line.png" width="260" alt="Panel in one-line layout"> | <img src="screenshots/panel/multiline.png" width="260" alt="Panel in multiline layout"> | <img src="screenshots/panel/system-tray.png" width="260" alt="System tray tooltip"> | <img src="screenshots/panel/focus-timer-panel.png" width="260" alt="Focus timer shown in the panel"> |
| Screen time, goal, timers and top applications | Rotating rows of information | Screen time and usage details in the tray tooltip | Live focus timer and progress ring |

### Dashboard
| Today | Edit mode | Calendar | Focus overview |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/dashboard/today.png" width="260" alt="Dashboard overview"> | <img src="screenshots/dashboard/edit-mode.png" width="260" alt="Dashboard edit mode"> | <img src="screenshots/dashboard/calendar.png" width="260" alt="Monthly usage calendar"> | <img src="screenshots/dashboard/focus-in-dashboard.png" width="260" alt="Focus section on the dashboard"> |
| Daily screen time, goal, timers and usage | Add, remove and rearrange sections | Daily usage at a glance | Focus time, breaks and task activity |

### Reports
| Day | Week | Month | Year | Focus |
|:---:|:---:|:---:|:---:|:---:|
| <img src="screenshots/reports/day.png" width="220" alt="Daily report"> | <img src="screenshots/reports/week.png" width="220" alt="Weekly report"> | <img src="screenshots/reports/month.png" width="220" alt="Monthly report"> | <img src="screenshots/reports/year.png" width="220" alt="Yearly report"> | <img src="screenshots/reports/focus-report.png" width="220" alt="Focus report"> |
| Hour by hour | Day by day | By day or week | By month or week | Focus sessions, breaks and tasks |

### Focus timer
| Pomodoro | Set a session length | Short break | Long break |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/focus/pomodoro-running.png" width="250" alt="Running Pomodoro session"> | <img src="screenshots/focus/pomodoro-set-timer.png" width="250" alt="Setting a Pomodoro session length"> | <img src="screenshots/focus/short-break.png" width="250" alt="Short break"> | <img src="screenshots/focus/long-break.png" width="250" alt="Long break"> |
| Focus session in progress | Adjust the timer directly in the ring | Short break between sessions | Longer break after a focus cycle |

| Flowmodoro | Flow break | Tasks | Task timer |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/focus/flowmodoro.png" width="250" alt="Flowmodoro session"> | <img src="screenshots/focus/flowmodoro-break.png" width="250" alt="Flowmodoro break"> | <img src="screenshots/focus/tasks.png" width="250" alt="Focus task list"> | <img src="screenshots/focus/task-timer.png" width="250" alt="A task with its own timer"> |
| Focus for as long as you like | A break based on the time you focused | Keep a to-do list alongside your sessions | Set a focus-time target for an individual task |

| Tasks from calendar files |
|:---:|
| <img src="screenshots/focus/tasks-calendar.png" width="300" alt="Tasks imported from calendar files"> |
| Read tasks from your selected iCalendar files |

### Goal, timers and notifications
| Screen goal and timers | Timer editor | Notifications |
|:---:|:---:|:---:|
| <img src="screenshots/timers/goal-and-timers.png" width="300" alt="Screen goal and application timers"> | <img src="screenshots/timers/editor.png" width="300" alt="Timer editor"> | <img src="screenshots/notifications/notifications.png" width="300" alt="Desktop notification"> |
| Daily goal and application or category limits | Set a daily amount or schedule | KDE notifications with your own messages |

### Settings
| General | Appearance | Timers | Notifications |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/settings/general.png" width="250" alt="General settings"> | <img src="screenshots/settings/appearance.png" width="250" alt="Appearance settings"> | <img src="screenshots/settings/timers.png" width="250" alt="Timer settings"> | <img src="screenshots/settings/notifications.png" width="250" alt="Notification settings"> |
| Choose what is monitored and recorded | Customize the widget and panel | Configure the screen goal and timers | Set up notification events, sounds and messages |

| Focus timer | Music | Tasks | Privacy |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/settings/focus-timer-settings.png" width="250" alt="Focus timer settings"> | <img src="screenshots/settings/focus-music.png" width="250" alt="Focus music settings"> | <img src="screenshots/settings/focus-tasks.png" width="250" alt="Focus task settings"> | <img src="screenshots/settings/focus-privacy.png" width="250" alt="Focus privacy settings"> |
| Configure Pomodoro and Flowmodoro | Manage your own music and playback | Manage saved and imported tasks | Choose what the Focus timer keeps |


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
- **Screen today, Screen goal, Timers, Focus, Categories, Top applications and a Calendar** on one page. The *Focus* section shows the phase, today's finished sessions and time focused, a Start / Pause / Resume button, and a link to the Focus tab. It also shows today's break time. Once there is focus or break time today it has a donut of **Pomodoro, Flowmodoro and the breaks**, a graph by hour and the tasks with the most time.
- **Calendar:** One month at a time, with a small donut on every day (that day's applications in their colors). Click a day to open its report.
- **Edit mode:** Use the pencil in the popup header to **move**, **remove** and **add back** sections, and to choose for every graph whether it is drawn as **smooth lines** or **rounded bars**.

### 📈 Reports
- **Periods:** Day, week, month and year, with previous / next buttons and a calendar to jump to any day.
- **Switch the view:** Month by day or by week, year by month or by week.
- **Drill-down:** Click a bar to open it: year -> month -> week -> day -> hour.
- **Interactive graphs:** A hover cursor with a badge that lists the values of the slot under the pointer; the donut, the list and the graph highlight the same item. Bars are stacked, with rounded ends, a dashed average line and the current bar emphasized.
- **Same sections as the Dashboard:** Screen, most used categories and most used applications, and you can edit the page in the same way.
- **Focus:** A *Focus* section shows the time focused, the **break time**, the number of sessions and the share that were finished, and, like the other sections, a **donut** and a **graph** (lines or bars, with drill-down), split into **Pomodoro** (red), **Flowmodoro** (purple), **Short break** (green), **Long break** (blue) and **Flow break** (light green). Under them are the time on each task and the applications used most while focusing. It only appears when the shown period has sessions.
  - Sessions and breaks are counted when they end, so the one that is running is not in the charts yet. A break counts for the time it ran (a skipped one too), if that is at least a minute. Breaks from before this version were not stored, so older days show none.
  - In the graph by hour, a session's time is counted from the hour it started; pauses are not stored.

### 🎯 Screen goal and timers
- **Daily screen goal:** Either an amount of screen time per day, or a **schedule** (days of the week with a start and end time).
- **Timers:** A daily limit for any **application** or **category**, either an amount of time per day or a schedule, each with a progress bar.
- **Notifications:** A warning a few minutes before a limit or end time (you choose how many, or none) and one when it is reached. Every notification is sent once per day and can be turned on or off on its own.
- **Popup, sound or both:** *Settings -> Notifications* has the tabs **Timers, Screen Goal** and **Focus**, each with a table of its events. Every event has a **Notification popup** switch, a **Sound** switch, a **Notification sound** box and a test button: it does what the event would do with the settings as shown (popup only, sound only, or both), before you apply them. Timer and goal sounds are off by default. Each tab has its own *Reset all to default* (the warning minutes are shared by Timers and Screen Goal).
- **All notifications off:** the switch is in *Settings -> General -> General -> Notifications*. While it is off there is no popup and no notification sound, and the Notifications page is read-only (the settings and messages stay visible).
- **Your own messages:** Change the title and text of every notification; a message left empty keeps following the language of your desktop. All messages are listed, whether their popup is on or not, and each has a **Test** button that shows it with example values (with the sound of its event, when that is on).

### 🍅 Focus timer (Pomodoro)
A Pomodoro and Flowmodoro timer in the third tab of the popup (**Dashboard | Reports | Focus**). It only keeps time and tells you: it does not block applications or websites and does not close anything. It is on by default and can be turned off in *Settings -> Focus*, which also hides the tab, its sections and its panel item.

- **Templates:** Choose a set of lengths with the **lengths chip** in the popup (it reads for example *25 / 5*), or in *Settings -> Focus -> Timer -> Lengths -> Template*. Focus / short break, with the long break: **15 / 3** (15 min after 4 sessions), **25 / 5** (15 min after 4, the default), **50 / 10** (30 min after 4), **52 / 17** (30 min after 4), **90 / 20** (30 min after 2). **Custom** is your own: in the popup it opens four fields (closed again with **Done**), in the settings you change the values below. Your own lengths are remembered while you use a template. The popup's choice is off while a phase runs or is paused; a change in the settings applies from the next phase.
- **Settings in tabs:** *Settings -> Focus* has the tabs **Timer, Music, Tasks** and **Privacy**; its notifications are in *Settings -> Notifications -> Focus*.
- **Flowmodoro:** Focus for as long as it goes well. Choose the **Flowmodoro** tab and press **Start**: the clock counts **up**, with no end and no interruption. There is nothing to fill, so a short arc goes round the ring while it runs and stands still while paused (it does not move when animations are switched off in the system settings). When you want a break, press the green **Break · N min** button: the session is saved as finished and the break is worked out from the time you focused, **1 minute of break for every 5 minutes** of focus by default (at least 1, at most 60 minutes). Choose the ratio (1:2 to 1:10) with the **Break 1:5** chip or in *Settings -> Focus -> Timer -> Flowmodoro*.
  - The round **stop** button ends the session without a break. After at least a minute, the time is saved as a finished session.
  - Pressing **Break** starts this **Flow break** at once, whether or not automatic breaks are on. It is shown in the break color with the *Flowmodoro* tab still selected; it can be paused or skipped. After it, or after skipping it, Flowmodoro is ready again. Choose *Pomodoro* to go back.
  - A break needs at least a minute of focus. **Reset** stops the session without a break (from a minute on it is kept as stopped). Pause, the screen lock and sleep work as in a Pomodoro session, and paused time earns no break.
  - Flowmodoro sessions count in today's figures and in the history, but not in the cycle of the long break, so the cycle dots are hidden. The right-click menu also offers *Take a N-minute break*.
  - With Do Not Disturb on, it is set an hour at a time and renewed while the session runs, so it still ends by itself if the widget goes away.
- **Phases:** Focus session, short break and, after every few sessions, a long break. Defaults: 25 / 5 / 15 minutes, a long break after 4 sessions (all changeable in *Settings -> Focus*; a change applies from the next phase). A long break, also one you choose yourself, ends the cycle.
- **Choosing in the tab:** Four tabs above the ring, **Pomodoro | Flowmodoro | Short break | Long break**, choose what Start begins, and the minutes are set **in the ring**: **−** and **+** buttons on both sides of the time (hold to repeat), or the **mouse wheel or touchpad scroll** anywhere over the ring (1 minute a step, 5 with Shift held; a touchpad's small steps are added up). They are there before a phase starts and set that one phase only; the lengths in the settings are not changed, and the round **reset** button goes back to them. While a phase runs or is paused the tabs and the buttons are locked.
- **Colours:** The ring, the Start button, the cycle dots and the selected tab are **red** for Pomodoro, **green** for a short break, **blue** for a long break and **purple** for Flowmodoro.
- **The Focus tab:** A progress ring with the time left and three controls under it: a round **reset** button, a large **Start / Pause / Resume** button and a round **skip** button. Below them are small chips, then today's sessions and time focused, and the latest sessions, one line each: time, task and length. The sub-tabs *Timer* and *Tasks* are above (*Tasks* is left out when turned off in the settings).
  - **Reset** stops a running or paused focus session and starts over (a session of at least a minute is kept in the history as stopped). Before a start it goes back from a length you set in the ring to the one in the settings. It is greyed out when there is nothing to reset.
  - **Skip** goes on to the next phase: it skips a break, and before or during a focus session it stops the session and goes to the short break, which waits for Start.
  - **Chips:** dots for your place in the cycle with the number of sessions finished today, the lengths, the task, and the sound with its own play / pause button (and *next*, when all sounds play one after the other).
- **Events:** *Settings -> Notifications -> Focus* has four events, **Focus starts, Focus ends, Break starts, Break ends**. The popups and sounds of the two "ends" are on by default, the two "starts" are off. "Ends" popups have action buttons (*Start break* / *Skip break*, *Start focus*) where your desktop shows them. Reminders and the texts of the messages are on the same tab. When a phase begins by itself right after another ends, only the "ends" popup and sound are used, if they are on. With Do Not Disturb on, the "Focus starts" popup may only appear in the notification history.
- **Reminders:** When a phase has ended and the next one does not start by itself, you are reminded every few minutes (5 by default), at most three times. Set the interval to 0 for no reminders.
- **Automatic phases:** Optionally start breaks, and the next focus session, by themselves.
- **Screen lock:** A running focus session pauses while the screen is locked (optional), and resumes when you unlock it. Breaks keep running.
- **Do Not Disturb (optional, off by default):** *Settings -> Focus -> Do Not Disturb -> Hold back notifications while a focus session runs* switches Plasma's own Do Not Disturb on when a session starts and off when it is paused, stopped or over, so other applications stay quiet while you work. It is set *until a few seconds before the planned end* of the session, so the widget's own "session finished" message is shown and it ends by itself even if Plasma is restarted. If Do Not Disturb is already on (by you, a schedule or an application) nothing is changed, and if you switch it off yourself during a session it stays off. Notifications that arrive meanwhile are kept in the notification history. It uses Plasma's `org.kde.notificationmanager` module; where that is missing the option does nothing and the settings page says so. Several widgets: the one that started a session is the one that switches it off, otherwise it ends at the planned end.
- **Sleep and restarts:** A running phase survives a restart of Plasma. While the computer sleeps, a running focus session waits (that time is not focus time), while a break keeps counting, because sleeping through a break is resting. If you were away for over an hour, the focus session is closed at the last moment the widget was running and recorded as not finished. A phase that ended long ago does not send a late notification.
- **Several widgets:** If the widget is on more than one panel, they follow the same timer, and a phase ending sends one notification, not one per widget.
- **Everywhere you want it:** A ring around the widget's icon with a live time (see [Panel and tooltip](#-panel-and-tooltip)), an optional **panel item** (off by default) with the phase and the time left, a **Focus** group in the tooltip, and entries in the right-click menu to show the tab, start / pause / resume, stop, and skip a break.
- **Privacy:** See [Privacy](#-privacy). In short: a database of its own, only the start, end, length and outcome of a session, the times of the breaks and, if application monitoring is on, its five most used applications. Nothing is sent anywhere.

### ✅ Tasks
A short to-do list of your own in the **Tasks** sub-tab of the Focus tab. It is kept on your computer, in the focus database, and connects to no online service. Two optional, read-only links are described below: your **KDE PIM** (Akonadi) tasks and `.ics` calendar files.

- **The list:** Add a task, tick it when it is done, change its title (double-click it or use the pencil) or delete it. Done tasks move to a *Done* list, with *Clear done*. Up to 200 tasks, 120 characters each. Imported tasks are **hidden, never deleted** (see below).
- **Focus on it:** Choose a task with *Focus on it* (or with the **task chip** of the Timer page) and the focus sessions are counted for it: each task shows how many sessions and how much time went into it, and the latest sessions show their task. Forgot to choose one? Each latest session has a small **task chip** (*Add task*) on its line to set, change or remove it afterwards; it appears once you have a task. A task given this way to the newest session also becomes the chosen task for the next ones, if none is chosen and no focus session is running. A task you finish during a session still gets that session, then the choice ends.
- **A timer for each task (optional):** The stopwatch button on a task sets its own focus length, from 1 to 180 minutes (say 15 for reading articles, 165 for a full IELTS practice test). Choosing that task sets the Pomodoro timer to it; a task without one, or *No task*, uses the length in the settings. Breaks and Flowmodoro are not affected, and a session that is already running keeps its length. The − and + buttons still change a single session. *Use the default* removes it. It works the same under *Saved tasks* in the settings.
- **Time left and automatic completion:** A task with its own timer shows how much of it is left, in the task list of the Timer page (with the due date after it, as in *Read article · 12 minutes left · Due today*) and on the Tasks sub-tab. Focus time counts from the moment the timer is set, or the task is reopened. A stopped session counts too, the next one gets only what is left, and Flowmodoro time counts as well. When the time is reached the task is **marked done**, a message says so, and **Reopen** takes it up again with its whole time. Tasks without a timer of their own are only marked done by hand. To turn this off, for a task you repeat every day for example, use *Settings -> Focus -> Tasks -> Time reached*.
- **Dashboard:** The Focus section shows the chosen task.
- **Off switch:** *Settings -> Focus -> Tasks* hides the sub-tab; the tasks are kept.
- **Due date (optional):** The calendar button, next to *Add* or on a task, sets one: *Today*, *Tomorrow*, *In a week* or any day of the month view, and *No due date* removes it. Open tasks with a date come first, earliest first, and say *Due today*, *Due tomorrow*, the day, or *Overdue*. It works the same under *Saved tasks* in the settings. It is a day without a time, and nothing reminds you of it.
- **Not included:** Reordering, tags, due times, reminders and writing anything back to other applications (the two imports below only read).
- **The same list in the settings:** *Settings -> Focus -> Tasks -> Saved tasks* shows the tasks of the widget. You can add, rename, finish, reopen, delete and hide them there. Changes are saved at once (without *Apply*) and show in the widget, and what you do in the widget shows in the open settings within a second.

#### 🗓 Tasks from KDE PIM (Akonadi)
Optional and **off by default**. Shows the tasks of **Kontact, KOrganizer and Zanshin**, including those of the accounts they sync (Google, Nextcloud and others).

- **Setting it up:** *Settings -> Focus -> Tasks -> Tasks from KDE PIM (Akonadi)*: turn it on and press *Apply*. *Check what KDE PIM has* says how many tasks were found, or why none could be read.
- **Where a task comes from:** Every imported task says *Imported from KDE PIM (Akonadi)* under its title, and the Tasks sub-tab and the settings explain it too.
- **Scanning for new tasks:** every 15 minutes by default (*Scan for new tasks every (minutes)*; 0 means no timed scans), shortly after the widget starts, and when the Tasks sub-tab comes on screen (at most once a minute). The widget itself has no scan button; *Settings -> Focus -> Tasks* shows **Last scan** and **Next scan**, has **Scan now**, and says why a scan failed. A scan that fell due while the computer slept is made soon after it wakes.
- **What it does:** Every open task that is not in the list yet is added. A task finished in KDE PIM is marked done here; a new title or due date is taken over, unless you changed it here.
- **Hide and show:** An imported task has a *Hide* button instead of a delete button. It moves to the folded **Hidden tasks** list, where *Show* brings it back. Hidden tasks stay hidden after a new scan and a restart. *Clear done* and the history retention also hide imported tasks. (Tasks that an earlier version of the widget let you delete come back as hidden.)
- **Deleted in KDE PIM:** When a scan no longer finds a task in Akonadi, the task says *Deleted in KDE PIM (Akonadi)* and gets a delete button, also in the hidden list. Nothing is removed until you press it (or clear the done tasks). If some entries of Akonadi could not be read, no task is marked, so that a task is not taken for deleted by mistake.
- **One direction only:** The widget never changes or deletes anything in KDE PIM. Marking a task done here does **not** mark it done there, and deleting one here (possible once it is gone from KDE PIM) only removes the widget's own copy.
- **How it works:** A Plasma widget has no interface to Akonadi's tasks (Plasma's calendar plugin gives only those with a due date, without their state). So the widget reads Akonadi's own database on your computer, **read-only**, with that database's command line client; the logic is in `contents/ui/js/akonadi.js`. SQLite, MariaDB / MySQL and PostgreSQL are supported. With the last two, Akonadi has to be running (open Kontact, KOrganizer or Zanshin).
- **What is kept:** Of each task the UID, the title, the due date (the day) and whether it is finished.
- **Limits:** Tasks from all task lists are shown; there is no choice of lists. Up to 200 tasks in the widget's list. A future change of Akonadi's database layout could stop the reading, which the widget then reports.

#### 📅 Tasks from calendar files (experimental)
Optional and **off by default**. It reads the to-dos of **iCalendar files (`.ics`)**: the file of an Akonadi "iCal" calendar resource, a folder of `.ics` files, or an export from Thunderbird, Nextcloud and similar.

- **Setting it up:** *Settings -> Focus -> Tasks from calendar files*: turn it on, then add a file or a folder (type the path, *Choose a file...*, *Choose a folder...*, or *Look for calendar files*, which lists the `.ics` files found in `.local/share`, Documents, Downloads and Calendars of your home folder, up to four levels down). A folder is searched three levels down, up to 200 files. At most 10 files or folders.
- **Importing:** The files are read when the widget starts (if Akonadi is on or an interval is set), when the Tasks sub-tab comes on screen (at most once a minute), and every so many minutes if you set *Read the files every (minutes)*. A file or folder that is missing or cannot be read is skipped without a message.
- **What it does:** Every open to-do (`VTODO`) that is not a task yet becomes a task, marked *Imported from a calendar file*. A to-do that is finished in the file (status completed or cancelled, a completed time or 100 %) is marked done here. A new title or due date in the file is taken over, unless you changed it here yourself. A task that you finish here stays finished.
- **Read-only:** Nothing is ever written to the files, and finishing a task here does not finish the to-do in your calendar. As with KDE PIM, an imported task is hidden, not deleted.
- **What is kept:** Only the UID, the title, the due date (the day, not the time) and the state of each to-do. Notes, people and alarms are not kept. The paths are kept in the widget's settings, so they are part of the backup.
- **Limits:** Files are read up to 1 MB each. Recurring to-dos count once. No tags, no due times, no write-back, and no support for CalDAV addresses: export or sync the calendar to a file first (for example with `vdirsyncer`).
- **Akonadi calendars:** for tasks that Akonadi holds (Google accounts, for example) use *Tasks from KDE PIM* above.

### 🎧 Sounds: alarms and music
Notification sounds are set in **Settings -> Notifications**, music in **Settings -> Focus -> Music** (there is no Sounds tab in the popup).

- **Event sounds:** A short sound (at most 15 seconds) for the events chosen in the tables of *Settings -> Notifications* (timers, screen goal and focus). "Ends" means the phase ended **by itself**, not when you stop or skip it; resuming a paused phase is not a "start". The defaults are sounds (`dialog-information.oga`, `dialog-question.oga`, `message-attention.oga`) from your system's sound theme in `/usr/share/sounds` (Ocean, else freedesktop); where the file is not installed, there is no sound (install your distribution's sound theme, for example `ocean-sound-theme`, or choose a file). For each event you can also choose another system sound, or **Choose a file...** for a sound of your own (played from where it is, never copied). The test button of the row plays it. For focus events, only the widget that makes the change plays it.
- **No music comes with the widget:** You add your own. Until you do, the Timer page shows a message that says where, with **Open settings** (then go to *Focus -> Music*) and **Don't show again**. The widget ships no sound files at all; event sounds come from your system's sound theme or from your own files.
- **Your own files:** *Add files...* in the music list lets you pick several audio files (MP3, Ogg, FLAC, WAV, M4A and everything else Qt Multimedia can play on your computer). Each file is opened when you add it: one that cannot be played is not added, and an error names it. The same goes for a notification sound of your own. The files stay where they are; the widget only remembers where. Rename or remove an entry in the list (up to 50 of your own; removing never touches the file).
- **What plays:** Choose it with the **sound chip** of the Timer page or in *Settings -> Focus -> Music*; it is one setting. Pick one sound (it repeats) or all of them, one after the other. Choosing while music plays switches at once; if it is paused, the next *Play* (or focus session) starts the new choice.
- **Starting it:** Nothing plays until you press the **play** button beside the sound chip on the Timer page or, with *Play while I focus*, start a focus session: the music then starts with the session and pauses when it is paused, stopped, interrupted by the screen lock, or a break begins. Music you started yourself is never stopped by the timer, and the option never starts music at the end of a break.
- **Internet addresses (optional):** An address of a stream or audio file (`http://` or `https://`) can be added too. This is **off by default**: switch on *Settings -> Focus -> Music -> Internet addresses*; until then the two fields below the switch are shown but read-only. See [Privacy](#-privacy).
- **Off switches:** Every event has its own *Sound* switch; the Focus tab of the notifications also has one for all its sounds, and *Music* has its own. *Empty my list...* deletes the list of your own sounds (never the files).
- **Volume:** The widget has no volume setting of its own: it plays at full level of its own audio stream, so **the volume is Plasma's**. Use the audio volume applet of the panel: *Applications* has a slider for this widget (and the main slider changes everything).
- **Not included:** A search for music, equalizer, shuffle, playing music of other programs, and YouTube. Playing a YouTube stream (for example Lofi Girl's) cannot be done by Qt Multimedia: it plays direct audio addresses only, and taking the audio out of a YouTube page is against YouTube's terms. The permitted way is YouTube's own embedded player (visible, at least 200 x 200 pixels), which would need QtWebEngine; and the music of Lofi Girl is not public domain, so a permission from them is wanted before a stream of theirs is built in or listed. Radio stations that publish a direct stream address can be added to the music list by you (see *Internet addresses*).

### 🧩 Panel and tooltip
- **Panel items:** Screen time, goal, timers, top applications, top categories and the focus timer, each turned on or off, **reordered by drag and drop**, with an optional icon and label, and a count where it lists several entries. Goal and timers can show the time used or the time left.
- **Layouts:** *One line*, or *Multiline* with several rows that take turns (as many rows as fit the panel, or a number you choose).
- **Panel font:** System font or your own: family, size, bold, italic, color, and a shadow or outline with its own color, intensity, radius and offset.
- **System tray:** Works in the system tray, where the tray decides the icon size.
- **Focus ring and live time:** While a focus session or a break runs, a ring goes around the icon in the panel and in the system tray. It fills as the time goes by (red for Pomodoro, green for a short or Flow break, blue for a long break), turns in a Flowmodoro session, and stands still and fades while paused. In a panel the live time is written by the icon: what is left, or the time so far in Flowmodoro (under the icon in a vertical panel). A tray icon has no room beside it, so the time is in its tooltip; you can also have the whole minutes shown inside the ring in place of the icon. Switches: *Settings -> Appearance -> Panel* (or *System Tray*) *-> While the Focus timer runs*. A hidden panel icon gets no ring.
- **Tooltip:** A tooltip of its own over the icon, with today's screen time, the screen state, the goal, the timers, the focus timer and the top applications, each of which can be turned off. While a timer runs, the tooltip starts with the ring, the phase, the time counting by the second and the task.

### 🎨 Customization
- **Date, time and duration formats:** Choose how dates, times and lengths of time are written everywhere.
- **Colors:** Colors for screen on / locked / off, for every application (or "Automatic") and for every category.
- **Popup:** Default tab, size, which header buttons are shown, and how many applications are shown first.
- **Translatable:** All texts go through KDE's `i18n`.

### 💾 Backup
- **Removing and adding the widget:** Plasma forgets the settings of a widget you remove. The widget keeps its own copy of them (settings of every page, timers and the screen goal) in a small database, and a newly added widget, with everything still at its defaults, takes them back. A widget that already has settings of its own is left alone. The copy starts with the first run of the version that has it: settings lost before that cannot be brought back. To start from the defaults again, reset the settings before you remove the widget, or delete the `advanced-digital-wellbeing-settings` database.
- **Export and import:** Save the history, timers, goal and settings (including the Focus, panel and calendar settings, but **not** the recorded focus sessions, the tasks or the list of sounds) as one JSON file (*Settings -> General -> History and Backup*), so nothing is lost on a reinstall or a new computer. The file has the same format as always, so exports from 1.0.0 can be imported.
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
    └── ui
        ├── main.qml             The widget: wires tracker, store, timers and views
        ├── panel/               The widget in the panel / tray and its tooltip
        ├── popup/               The popup: Dashboard, Reports and Focus tabs
        ├── components/
        │   ├── core/            Usage tracker, store, SQLite backend, timer engine, category lookup,
        │   │                    focus timer (FocusEngine), its database (FocusBackend), notifier,
        │   │                    the music player and the event sounds (FocusSounds, FocusPlayer, EventSound, FocusAlarm, FocusSoundCatalog),
        │   │                    the calendar and KDE PIM import (FocusCalendar) and Do Not Disturb (FocusQuiet, FocusDnd)
        │   ├── format/          Translated names and texts (durations, schedules, categories)
        │   ├── charts/          Donut charts and line / bar graphs, each with a
        │   │   ├── pie/         Qt Graphs, KDE Quick Charts and Canvas backend
        │   │   └── lines/
        │   ├── focus/           The progress ring, the timer and tasks pages (with a row for each task) of the Focus tab
        │   ├── sections/        Dashboard and Reports sections (groups, goal, timers, focus, calendar)
        │   └── widgets/         Small reusable controls (tab bar, pickers, editors)
        ├── config/              Settings pages
        │   ├── tabs/            Tabs of the General, Appearance, Focus and Notifications pages
        │   ├── controls/        Form building blocks (grid, rows, switches, color fields)
        │   ├── editors/         Panel items, notification messages, application colors
        │   └── backup/          Export and import
        ├── look/                Shared formats and colors (singleton)
        └── js/                  Pure JavaScript libraries (usage maths, database SQL, layout, panel, transfer,
                                 focus timer rules in focus.js, focus database SQL in focusdb.js, iCalendar reading in ical.js, KDE PIM reading in akonadi.js…)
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
- **For the notification sounds and the music:** only the sound files of your system's sound theme, the audio files you choose, when they are played (they are read by Qt Multimedia like any player does), and the internet addresses you add.
- **For the calendar import (off by default):** only the `.ics` files and folders you add, and only when you press *Import* (or at the interval you set). Of each to-do the UID, the title, the due date and whether it is finished are read; the rest of the file is dropped at once.
- **For KDE PIM tasks (off by default):** Akonadi's database on this computer (and its settings file, to find it). Only to-do entries are selected; events, contacts and mail are not read. The widget receives each to-do entry as it is stored, keeps its UID, title, due date and state, and drops the rest at once.
- **For Do Not Disturb (off by default):** Plasma's own Do Not Disturb setting: it is set during a focus session and taken back afterwards. Nothing about it is stored by the widget.

It does **not** read window titles, documents, web addresses, keystrokes, screen contents or your personal files (the only files it opens are the audio files you play as notification sounds or music, and the calendar files and the KDE PIM tasks of the optional task imports), and it does not use your camera, microphone or contacts.

### What runs on your computer
To get the information above the widget runs a few short, fixed shell commands through Plasma's own executable data engine: `busctl` (lock state), `pactl` (sound, only in that mode), and `find`, `grep` and `awk` on `.desktop` files. With the optional calendar import also `find`, `head` and `base64` on the calendar files and folders you added, and with *Look for calendar files* a `find` for `.ics` files; they only read. With *Tasks from KDE PIM* on, `sqlite3 -readonly` (or `mariadb`, `mysql` or `psql`) runs one `SELECT`, and for very large or compressed entries `xz`, `od` and `basenc` read them from Akonadi's own folder. A database password, where there is one, is passed to the client in its environment, never on the command line. Application ids are checked against a strict pattern before they are used in a command. The backup export and import also go through the shell, with the text sent as base64, so nothing in it can be taken for a command.

### What is stored on your computer
- **Your usage history** in an SQLite database in plasmashell's QML offline storage, normally `~/.local/share/plasmashell/QML/OfflineStorage/Databases/` (the file name is derived from the database name `advanced-digital-wellbeing`; `grep -rl advanced-digital-wellbeing ~/.local/share --include='*.ini'` finds it). The database is not encrypted, so anyone who can read your home folder can read your history. Applications you exclude are not recorded at all.
- **Your focus sessions** in a second SQLite database next to the first, named `advanced-digital-wellbeing-focus`. For each session it holds the start, the end, how long it ran, whether it was finished or stopped early and which task it was for (only a number, never the title). If application monitoring is on (*Settings -> General -> Monitoring*), the five applications used most during the session are stored as well; excluded applications are never stored, and with monitoring off no application is stored. For each break of a minute or more it holds the start, the end, how long it ran and whether it was a short, long or Flow break. It also holds **your tasks**, as you typed them, with their due dates and timer lengths, **your list of music** (the name you gave, and the location of the file or the internet address; never the audio itself; the choice of alarm sounds is a setting, not in the database), **the to-dos you imported** (as tasks, with the UID of each to-do, where it came from, and which ones you hid), and the state of the timer that is running now (the phase and when it ends), so a restart of Plasma does not lose it. It is not encrypted either. Sessions are deleted after the time set for the usage history (*Keep history for*), or at any time with *Settings -> Focus -> Delete focus history*. Your own tasks that have been done for longer than that are deleted too (imported ones are hidden), your list of music can be emptied with *Empty my list*, and every task can be deleted at once from the widget's own database with *Delete all tasks* (which also forgets which imported tasks you hid); the title is then gone from everywhere, and the sessions that were for it stay without a task. Without the Qt module `QtQuick.LocalStorage`, no sessions are kept and the tasks, sounds and the calendar and KDE PIM imports cannot be used.
- **Your timers, goal and settings** in the widget's Plasma configuration (`~/.config/plasma-org.kde.plasma.desktop-appletsrc`), a plain text file like the settings of every Plasma widget. Without the Qt module `QtQuick.LocalStorage` the usage history is also kept there, and so is history recorded by version 1.0.0 or earlier until it has been moved to the database.
- **A copy of your settings** in a third SQLite database, `advanced-digital-wellbeing-settings`: the settings, timers and screen goal as above, including the applications you excluded and the paths of your calendar files. It is what brings them back when you add the widget again.
- **Backup files** only if you export one, in the place you choose.
- The retention you set decides how long monthly totals are kept; older data is deleted for good (*Settings -> General -> History and Backup*).

To erase the history, use **Settings -> General -> History and Backup -> Delete all history**. Removing the widget from your panel or desktop does **not** delete the database, so a widget you add later picks the history up again; to remove it completely, delete the database files found with the command above (and the widget's entries from the configuration file). The same goes for the focus database: it is found with the command above too (`advanced-digital-wellbeing-focus`), and *Delete focus history* empties it without removing the widget.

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

