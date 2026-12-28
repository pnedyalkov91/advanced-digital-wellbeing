/*
 * Copyright 2026 Petar Nedyalkov
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public License as
 * published by the Free Software Foundation; either version 3 of
 * the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

.pragma library

// The Pomodoro logic of the Focus tab, as pure functions: nothing in here touches
// Plasma, a clock or a database, so it can be tested outside of Plasma. Every
// function that changes the timer takes the state and the time `now` (ms since
// epoch) and returns a NEW state; FocusEngine.qml owns the state, the clock and the
// storage.
//
// The timer counts on the wall clock (`endsAt`), not by counting ticks, so it stays
// right when the shell is busy. Time the computer spent off or asleep does not
// count as focus time (see absorbGap).
//
// A state is
//   rev          counts every change; the database only accepts a change made from
//                the state it holds (see focusdb.commit), so two widgets (one in each
//                panel) cannot both finish the same phase
//   phase        "idle", "focus", "short" (short break) or "long" (long break)
//   next         what Start begins while idle: "focus", "short" or "long"
//   running      the clock is running; false while paused or idle
//   pausedBy     "user" or "lock" while paused, else ""
//   endsAt       when the phase ends (running)
//   leftMs       time left (paused)
//   startedAt    when the phase began; it is also the id of the phase
//   plannedMs    length of the phase
//   runSince     when the current stretch of running began
//   activeMs     time run before that stretch (pauses are not in it)
//   cycle        focus sessions finished since the last long break
//   waitingSince idle after a phase: since when, for the reminders (0 = no reminders)
//   reminders    reminders sent since then
//   flow         the focus sessions are Flowmodoro ones (kept through the breaks)
//   earned       a break that a Flowmodoro session earned (running or paused; or, stored by
//                an earlier version, waiting with its length in nextMin)
//
// Flowmodoro: a focus session with no set length. It counts up (endsAt and plannedMs
// are 0, so it never ends by itself) until the person takes the break, which lasts a
// part of the time that was focused (see finishFlow).

// A gap between two ticks longer than this means the computer slept or the shell
// stalled
var MAX_GAP_MS = 5000
// A phase that ended longer ago than this ended unseen: no notification, and
// nothing starts by itself
var STALE_MS = 120000
// A focus session that was left alone for longer than this (the computer off or asleep
// while it ran) is given up instead of waiting for the person to come back
var ABANDON_MS = 3600 * 1000
// A stopped focus session shorter than this is not recorded
var MIN_RECORD_MS = 60000
// How many reminders are sent after a phase ended
var REMINDER_MAX = 3
// Waiting longer than this for the next phase starts a new cycle
var STALE_WAIT_MS = 3 * 3600 * 1000

var PHASES = ["idle", "focus", "short", "long"]
var NEXT_PHASES = ["focus", "short", "long"]

function _int(value, fallback, lo, hi) {
    var n = Math.floor(Number(value))
    if (!isFinite(n)) {
        return fallback
    }
    return Math.min(hi, Math.max(lo, n))
}

function _num(value) {
    var n = Number(value)
    return isFinite(n) && n > 0 ? n : 0
}

function _pad(n) {
    return n < 10 ? "0" + n : String(n)
}

function _copy(state) {
    var out = {}
    for (var key in state) {
        if (Object.prototype.hasOwnProperty.call(state, key)) {
            out[key] = state[key]
        }
    }
    return out
}

// The lengths and habits, every value in its range. `raw` is what the settings hold:
// { focusMin, shortMin, longMin, longEvery, autoBreak, autoFocus }
function normalizeSettings(raw) {
    var src = raw && typeof raw === "object" ? raw : {}
    return {
        focusMin: _int(src.focusMin, 25, 1, 180),
        shortMin: _int(src.shortMin, 5, 1, 60),
        longMin: _int(src.longMin, 15, 1, 120),
        longEvery: _int(src.longEvery, 4, 2, 12),
        autoBreak: src.autoBreak === true,
        autoFocus: src.autoFocus === true,
        // Flowmodoro: minutes of focus for one minute of break
        flowRatio: _int(src.flowRatio, 5, 2, 10)
    }
}

// Ready-made sets of lengths (templates): minutes of focus, short break and long break,
// and the sessions before a long one. Anything else is "custom".
var TEMPLATES = [
    { key: "15-3", focusMin: 15, shortMin: 3, longMin: 15, longEvery: 4 },
    { key: "25-5", focusMin: 25, shortMin: 5, longMin: 15, longEvery: 4 },
    { key: "50-10", focusMin: 50, shortMin: 10, longMin: 30, longEvery: 4 },
    { key: "52-17", focusMin: 52, shortMin: 17, longMin: 30, longEvery: 4 },
    { key: "90-20", focusMin: 90, shortMin: 20, longMin: 30, longEvery: 2 }
]

// The key of the template that has exactly these lengths, "" when none has
function templateOf(lengths) {
    for (var i = 0; i < TEMPLATES.length; i++) {
        var t = TEMPLATES[i]
        if (lengths && t.focusMin === lengths.focusMin && t.shortMin === lengths.shortMin && t.longMin === lengths.longMin && t.longEvery === lengths.longEvery) {
            return t.key
        }
    }
    return ""
}

// The lengths of a template, or null
function templateLengths(key) {
    for (var i = 0; i < TEMPLATES.length; i++) {
        if (TEMPLATES[i].key === key) {
            return _copy(TEMPLATES[i])
        }
    }
    return null
}

// The person's own lengths as they are stored, "focus,short,long,sessions"
function lengthsText(lengths) {
    return [lengths.focusMin, lengths.shortMin, lengths.longMin, lengths.longEvery].join(",")
}

// ... and back; null when nothing (usable) is stored
function parseLengths(text) {
    var m = /^(\d{1,3}),(\d{1,3}),(\d{1,3}),(\d{1,2})$/.exec(String(text === undefined || text === null ? "" : text))
    if (!m) {
        return null
    }
    var s = normalizeSettings({ focusMin: m[1], shortMin: m[2], longMin: m[3], longEvery: m[4] })
    return { focusMin: s.focusMin, shortMin: s.shortMin, longMin: s.longMin, longEvery: s.longEvery }
}

function isBreak(phase) {
    return phase === "short" || phase === "long"
}

function phaseMs(settings, phase) {
    var minutes = phase === "long" ? settings.longMin : phase === "short" ? settings.shortMin : settings.focusMin
    return minutes * 60000
}

// The longest a phase can be, in minutes (the same as the settings allow)
function maxMinutes(phase) {
    return phase === "long" ? 120 : phase === "short" ? 60 : 180
}

// What Start begins from waiting: the length chosen in the Focus tab for this one
// phase, or the one of the settings
function plannedNext(state, settings) {
    if (state.flow === true && state.next === "focus") {
        return 0
    }
    var chosen = state.nextMin > 0 ? state.nextMin : 0
    return chosen > 0 ? chosen * 60000 : phaseMs(settings, state.next)
}

function _minutes(settings, phase) {
    return Math.round(phaseMs(settings, phase) / 60000)
}

// Nothing running; `next` is what Start begins. `nextMin` is a length in minutes that
// was chosen in the Focus tab for it (0: the length of the settings); it is for that one
// phase and is gone when the phase is over.
function idleState(next, cycle, rev, waitingSince, flow) {
    return {
        flow: flow === true,
        earned: false,
        rev: rev,
        phase: "idle",
        next: NEXT_PHASES.indexOf(next) >= 0 ? next : "focus",
        nextMin: 0,
        running: false,
        pausedBy: "",
        endsAt: 0,
        leftMs: 0,
        startedAt: 0,
        plannedMs: 0,
        runSince: 0,
        activeMs: 0,
        cycle: cycle,
        waitingSince: waitingSince > 0 ? waitingSince : 0,
        reminders: 0
    }
}

// A stored state (or anything else) -> a state that is valid in every field
function normalizeState(raw) {
    if (!raw || typeof raw !== "object") {
        return idleState("focus", 0, 0, 0)
    }
    var rev = _int(raw.rev, 0, 0, 1e12)
    var cycle = _int(raw.cycle, 0, 0, 100)
    var phase = PHASES.indexOf(raw.phase) >= 0 ? raw.phase : "idle"
    if (phase === "idle") {
        var waiting = idleState(raw.next, cycle, rev, _num(raw.waitingSince), raw.flow === true)
        waiting.reminders = _int(raw.reminders, 0, 0, REMINDER_MAX)
        waiting.nextMin = _int(raw.nextMin, 0, 0, maxMinutes(waiting.next))
        waiting.earned = raw.earned === true && waiting.nextMin > 0 && isBreak(waiting.next)
        return waiting
    }
    var flow = raw.flow === true
    if (flow && phase === "focus") {
        var on = raw.running === true
        if (on && _num(raw.runSince) <= 0) {
            return idleState("focus", cycle, rev, 0, true)
        }
        var session = _flowState(rev, cycle, _num(raw.startedAt))
        session.running = on
        session.pausedBy = on ? "" : (raw.pausedBy === "lock" ? "lock" : "user")
        session.runSince = on ? _num(raw.runSince) : 0
        session.activeMs = _num(raw.activeMs)
        return session
    }
    var planned = _num(raw.plannedMs)
    var running = raw.running === true
    if (planned <= 0 || (running && _num(raw.endsAt) <= 0)) {
        return idleState("focus", cycle, rev, 0, flow)
    }
    return {
        flow: flow,
        earned: raw.earned === true && flow && isBreak(phase),
        rev: rev,
        phase: phase,
        next: "focus",
        nextMin: 0,
        running: running,
        pausedBy: running ? "" : (raw.pausedBy === "lock" ? "lock" : "user"),
        endsAt: running ? _num(raw.endsAt) : 0,
        leftMs: Math.min(planned, _num(raw.leftMs)),
        startedAt: _num(raw.startedAt),
        plannedMs: planned,
        runSince: running ? _num(raw.runSince) : 0,
        activeMs: Math.min(planned * 4, _num(raw.activeMs)),
        cycle: cycle,
        waitingSince: 0,
        reminders: 0
    }
}

// A running Flowmodoro session, as it is when it starts at `now`
function _flowState(rev, cycle, now) {
    return {
        flow: true,
        earned: false,
        rev: rev,
        phase: "focus",
        next: "focus",
        nextMin: 0,
        running: true,
        pausedBy: "",
        endsAt: 0,
        leftMs: 0,
        startedAt: now,
        plannedMs: 0,
        runSince: now,
        activeMs: 0,
        cycle: cycle,
        waitingSince: 0,
        reminders: 0
    }
}

// A Flowmodoro session, running or paused
function isFlow(state) {
    return state.phase === "focus" && state.flow === true
}

// Starts `phase` from the beginning, running; `lengthMs` (optional) instead of the length
// of the settings
function begin(state, settings, now, phase, lengthMs) {
    if (phase === "focus" && state.flow === true) {
        return _flowState(state.rev + 1, state.cycle, now)
    }
    var length = lengthMs > 0 ? lengthMs : phaseMs(settings, phase)
    return {
        flow: state.flow === true,
        earned: false,
        rev: state.rev + 1,
        phase: phase,
        next: "focus",
        nextMin: 0,
        running: true,
        pausedBy: "",
        endsAt: now + length,
        leftMs: length,
        startedAt: now,
        plannedMs: length,
        runSince: now,
        activeMs: 0,
        cycle: state.cycle,
        waitingSince: 0,
        reminders: 0
    }
}

// The Start button: begins what is next, or resumes a paused phase. A phase that is
// running is left as it is. Waiting for hours for the next phase starts a new cycle.
function start(state, settings, now) {
    if (state.phase === "idle") {
        var phase = state.next
        var from = state
        var length = plannedNext(state, settings)
        if (state.waitingSince > 0 && now - state.waitingSince > STALE_WAIT_MS) {
            if (phase !== "focus") {
                length = 0
            }
            phase = "focus"
            from = _copy(state)
            from.cycle = 0
        }
        var begun = begin(from, settings, now, phase, length)
        begun.earned = state.earned === true && isBreak(phase)
        return begun
    }
    return state.running ? state : resume(state, now)
}

// The tabs of the Focus tab: what Start begins from waiting ("focus", "short" or "long").
// Only while nothing runs. The length chosen for another phase is dropped, and the
// reminders of what was waiting stop, as the person chose something else.
// "flow" is a focus session too, a Flowmodoro one; "focus" goes back to Pomodoro.
function setNext(state, phase) {
    var next = phase === "flow" ? "focus" : phase
    var flow = phase === "flow" || (phase !== "focus" && state.flow === true)
    if (state.phase !== "idle" || NEXT_PHASES.indexOf(next) < 0 || (next === state.next && flow === (state.flow === true) && state.earned !== true)) {
        return state
    }
    var out = _copy(state)
    out.rev = state.rev + 1
    out.next = next
    out.flow = flow
    out.earned = false
    out.nextMin = 0
    out.waitingSince = 0
    out.reminders = 0
    return out
}

// The length of what Start begins, chosen in the Focus tab, in minutes; the settings keep
// their own. A length that is the one of the settings is no choice at all.
function setNextMinutes(state, settings, minutes) {
    if (state.phase !== "idle" || (state.flow === true && state.next === "focus")) {
        return state
    }
    var chosen = _int(minutes, 0, 1, maxMinutes(state.next))
    if (chosen * 60000 === phaseMs(settings, state.next)) {
        chosen = 0
    }
    if (chosen === state.nextMin) {
        return state
    }
    var out = _copy(state)
    out.rev = state.rev + 1
    out.nextMin = chosen
    out.earned = false
    return out
}

// Pauses a running phase; `by` is "user" or "lock"
function pause(state, now, by) {
    if (state.phase === "idle" || !state.running) {
        return state
    }
    var out = _copy(state)
    out.rev = state.rev + 1
    out.running = false
    out.pausedBy = by === "lock" ? "lock" : "user"
    out.leftMs = isFlow(state) ? 0 : Math.max(0, state.endsAt - now)
    out.activeMs = state.activeMs + Math.max(0, now - state.runSince)
    out.endsAt = 0
    out.runSince = 0
    return out
}

function resume(state, now) {
    if (state.phase === "idle" || state.running) {
        return state
    }
    var out = _copy(state)
    out.rev = state.rev + 1
    out.running = true
    out.pausedBy = ""
    out.endsAt = isFlow(state) ? 0 : now + state.leftMs
    out.runSince = now
    out.leftMs = 0
    return out
}

// Time left in ms (0 when idle)
function remaining(state, now) {
    if (state.phase === "idle" || isFlow(state)) {
        return 0
    }
    return state.running ? Math.max(0, state.endsAt - now) : state.leftMs
}

// Time actually run in the phase so far, without pauses
function activeMs(state, now) {
    if (state.phase === "idle") {
        return 0
    }
    return state.activeMs + (state.running ? Math.max(0, now - state.runSince) : 0)
}

function isDue(state, now) {
    return state.running && state.endsAt > 0 && now >= state.endsAt
}

// The computer was off, asleep or the shell was stalled for `gapMs`: a focus session
// waits for it (that time is not focus time, as the tracker does not count it either).
// A break goes on by the clock: sleeping through it is resting.
function absorbGap(state, gapMs) {
    if (!state.running || state.phase !== "focus" || !(gapMs > 0)) {
        return state
    }
    var out = _copy(state)
    out.rev = state.rev + 1
    out.endsAt = isFlow(state) ? 0 : state.endsAt + gapMs
    out.runSince = state.runSince + gapMs
    return out
}

// A running phase reached its end.
//   -> { state, session, event }
// `session` is the focus session to record (null after a break) and `event` what to
// tell the user: { kind: "focusDone" | "breakDone", minutes, next, nextMinutes, stale }.
// After a focus session the next phase is a short break, or a long one when
// `longEvery` sessions are done. The next phase starts by itself only when the
// settings say so and the phase did not end unseen (stale).
function complete(state, settings, now) {
    if (state.phase === "idle" || !state.running || isFlow(state)) {
        return { state: state, session: null, event: null }
    }
    var stale = now - state.endsAt > STALE_MS
    var minutes = Math.round(state.plannedMs / 60000)
    var base
    var nextPhase
    var nextState
    if (state.phase === "focus") {
        var done = state.cycle + 1
        var long = done >= settings.longEvery
        nextPhase = long ? "long" : "short"
        base = _copy(state)
        base.cycle = long ? 0 : done
        nextState = settings.autoBreak && !stale ? begin(base, settings, now, nextPhase) : idleState(nextPhase, base.cycle, state.rev + 1, stale ? 0 : now, state.flow)
        return {
            state: nextState,
            session: {
                started: state.startedAt,
                ended: state.endsAt,
                planned: state.plannedMs,
                secs: Math.round((state.activeMs + Math.max(0, state.endsAt - state.runSince)) / 1000),
                completed: true
            },
            event: { kind: "focusDone", minutes: minutes, next: nextPhase, nextMinutes: _minutes(settings, nextPhase), stale: stale }
        }
    }
    nextPhase = "focus"
    // A long break, even one chosen by hand, ends the cycle
    var cycleAfter = state.phase === "long" ? 0 : state.cycle
    base = _copy(state)
    base.cycle = cycleAfter
    nextState = settings.autoFocus && !stale ? begin(base, settings, now, nextPhase) : idleState(nextPhase, cycleAfter, state.rev + 1, stale ? 0 : now, state.flow)
    return {
        state: nextState,
        session: null,
        event: { kind: "breakDone", minutes: minutes, next: nextPhase, nextMinutes: _minutes(settings, nextPhase), stale: stale }
    }
}

// The Stop button: gives up the phase and goes back to waiting for a focus session.
//   -> { state, session }
// A focus session that ran for at least a minute is recorded: a Pomodoro as not
// completed, a Flowmodoro (which has no end to reach) as completed, without a break.
function stop(state, now) {
    if (state.phase === "idle") {
        return { state: state, session: null }
    }
    var session = null
    if (state.phase === "focus") {
        var ran = activeMs(state, now)
        if (ran >= MIN_RECORD_MS) {
            session = {
                started: state.startedAt,
                ended: now,
                planned: state.plannedMs,
                secs: Math.round(ran / 1000),
                completed: isFlow(state)
            }
        }
    }
    return { state: idleState("focus", state.cycle, state.rev + 1, 0, state.flow), session: session }
}

// The break that ends now, as it is recorded for the statistics, or null when there is
// none to record: the phase is not a break, or it ran less than a minute. Paused time is
// not in it, and it is never longer than the break was set to. `kind` is "short", "long"
// or "flow" (the break a Flowmodoro session earned).
function breakRecord(state, now) {
    if (!isBreak(state.phase)) {
        return null
    }
    var at = state.running && state.endsAt > 0 ? Math.min(now, state.endsAt) : now
    var ran = Math.min(activeMs(state, at), state.plannedMs)
    if (ran < MIN_RECORD_MS) {
        return null
    }
    return {
        started: state.startedAt,
        ended: at,
        planned: state.plannedMs,
        secs: Math.round(ran / 1000),
        completed: ran >= state.plannedMs,
        kind: state.earned === true ? "flow" : state.phase
    }
}

// Is there a break to skip: one running, paused or waiting to be started
function hasBreak(state) {
    return isBreak(state.phase) || (state.phase === "idle" && isBreak(state.next))
}

// "Skip the break": on to waiting for the next focus session (no reminders for it)
function skipBreak(state) {
    if (!hasBreak(state)) {
        return state
    }
    return idleState("focus", state.cycle, state.rev + 1, 0, state.flow)
}

// The break of a Flowmodoro session, running, paused or waiting. It belongs to the
// Flowmodoro tab; a short break chosen by hand does not.
function isFlowBreak(state) {
    return state.earned === true && isBreak(state.phase === "idle" ? state.next : state.phase)
}

// The break that `focusMs` of Flowmodoro focus earns, in minutes
function flowBreakMinutes(focusMs, ratio) {
    var minutes = Math.round(focusMs / _int(ratio, 5, 2, 10) / 60000)
    return Math.min(maxMinutes("short"), Math.max(1, minutes || 0))
}

// "Take a break": ends a Flowmodoro session of at least a minute.
//   -> { state, session, minutes }
// The session is recorded as completed and the break it earned begins at once, whatever
// the setting for automatic breaks: asking for it was the start. Not part of the
// Pomodoro cycle.
function finishFlow(state, settings, now) {
    var ran = isFlow(state) ? activeMs(state, now) : 0
    if (ran < MIN_RECORD_MS) {
        return { state: state, session: null, minutes: 0 }
    }
    var minutes = flowBreakMinutes(ran, settings.flowRatio)
    var next = begin(state, settings, now, "short", minutes * 60000)
    next.earned = true
    return {
        state: next,
        session: { started: state.startedAt, ended: now, planned: 0, secs: Math.round(ran / 1000), completed: true },
        minutes: minutes
    }
}

// Is it time for another reminder that a phase is waiting to be started? `everyMs`
// is the setting (0 = no reminders); they come one interval apart, REMINDER_MAX at most.
function reminderDue(state, now, everyMs) {
    if (!(everyMs > 0) || state.phase !== "idle" || !(state.waitingSince > 0) || state.reminders >= REMINDER_MAX) {
        return false
    }
    return now - state.waitingSince >= everyMs * (state.reminders + 1)
}

// "breakWaiting" or "focusWaiting": the notification message of the reminder
function reminderKind(state) {
    return isBreak(state.next) ? "breakWaiting" : "focusWaiting"
}

function markReminded(state) {
    var out = _copy(state)
    out.rev = state.rev + 1
    out.reminders = state.reminders + 1
    return out
}

// ms -> "24:59", or "1:05:00" from an hour on. Rounded up, so a phase starts at its
// full length.
function clock(ms) {
    var total = Math.max(0, Math.ceil((ms || 0) / 1000))
    var h = Math.floor(total / 3600)
    var m = Math.floor((total % 3600) / 60)
    var s = total % 60
    return h > 0 ? h + ":" + _pad(m) + ":" + _pad(s) : _pad(m) + ":" + _pad(s)
}

// Applications used in a focus session ------------------------------------------------

// Adds `secs` to each of the applications now counted ([{ key, name }]) in the
// accumulator { key: { name, secs } }, which is changed in place
function addApps(acc, counted, secs) {
    for (var i = 0; i < counted.length; i++) {
        var key = counted[i].key
        if (!key || key === "__proto__") {
            continue
        }
        if (!Object.prototype.hasOwnProperty.call(acc, key)) {
            acc[key] = { name: counted[i].name || key, secs: 0 }
        }
        acc[key].secs += secs
    }
}

// The accumulator as a list of the most used, [{ key, name, secs }], secs rounded
function topApps(acc, count) {
    var list = []
    for (var key in acc) {
        if (Object.prototype.hasOwnProperty.call(acc, key) && Math.round(acc[key].secs) >= 1) {
            list.push({ key: key, name: acc[key].name, secs: Math.round(acc[key].secs) })
        }
    }
    list.sort(function (a, b) {
        return b.secs - a.secs
    })
    return list.slice(0, count)
}

// A stored list -> [{ key, name, secs }] with only valid entries
function cleanApps(value) {
    var out = []
    if (!Array.isArray(value)) {
        return out
    }
    for (var i = 0; i < value.length; i++) {
        var item = value[i]
        if (item && typeof item === "object" && typeof item.key === "string" && item.key !== "" && item.key !== "__proto__" && isFinite(Number(item.secs)) && Number(item.secs) > 0) {
            out.push({ key: item.key, name: typeof item.name === "string" ? item.name : item.key, secs: Math.round(Number(item.secs)) })
        }
    }
    return out
}

// An accumulator from a stored list
function appsFromList(list) {
    var acc = {}
    var clean = cleanApps(list)
    for (var i = 0; i < clean.length; i++) {
        acc[clean[i].key] = { name: clean[i].name, secs: clean[i].secs }
    }
    return acc
}

// The text stored for a session's applications -> a list (empty when unreadable)
function parseApps(text) {
    try {
        return cleanApps(JSON.parse(text))
    } catch (e) {
        return []
    }
}

// Several sessions' lists added up -> the `count` most used
function mergeApps(lists, count) {
    var acc = {}
    for (var i = 0; i < lists.length; i++) {
        var clean = cleanApps(lists[i])
        for (var j = 0; j < clean.length; j++) {
            addApps(acc, [{ key: clean[j].key, name: clean[j].name }], clean[j].secs)
        }
    }
    return topApps(acc, count)
}

// Statistics ---------------------------------------------------------------------------

// The focus and break time of a period, split for the Dashboard and Reports.
//   rows: the stored sessions of the period: [{ day, started, planned, secs, task }]
//         (planned is 0 for a Flowmodoro session), and its breaks: [{ day, started,
//         secs, rest }] with rest "short", "long" or "flow"
//   bars, unit: the slots of Usage.report() ("hour", "day", "week" or "month")
// -> { total, focus, rest,
//      kinds: [{ id: "pomodoro"|"flow"|"short"|"long"|"flowBreak", secs, sessions,
//                values: [secs per slot] }],
//      tasks: [{ title, secs, sessions }], biggest first }
// total is focus + rest; the tasks have focus time only.
// A kind with no time is left out. Only when a session started and how long it ran are
// stored, not its pauses: its time is counted in the hours from its start on.
function breakdown(rows, bars, unit) {
    var slots = bars || []
    var ids = ["pomodoro", "flow", "short", "long", "flowBreak"]
    var rests = { short: 2, long: 3, flow: 4 }
    var kinds = ids.map(function (id) {
        return { id: id, secs: 0, sessions: 0, values: slots.map(function () { return 0 }) }
    })
    var tasks = {}
    var total = 0
    var rest = 0
    var list = rows || []
    for (var i = 0; i < list.length; i++) {
        var row = list[i]
        var secs = Math.max(0, Math.floor(Number(row.secs) || 0))
        if (secs === 0) {
            continue
        }
        var isRest = Object.prototype.hasOwnProperty.call(rests, row.rest)
        var kind = kinds[isRest ? rests[row.rest] : Number(row.planned) > 0 ? 0 : 1]
        kind.secs += secs
        kind.sessions++
        total += secs
        if (isRest) {
            rest += secs
        }
        if (row.task && !isRest) {
            var name = "$" + row.task
            if (!Object.prototype.hasOwnProperty.call(tasks, name)) {
                tasks[name] = { title: String(row.task), secs: 0, sessions: 0 }
            }
            tasks[name].secs += secs
            tasks[name].sessions++
        }
        if (unit === "hour") {
            var at = new Date(Number(row.started))
            var hour = at.getHours()
            var offset = at.getMinutes() * 60 + at.getSeconds()
            var left = secs
            while (left > 0 && hour < slots.length) {
                // What runs past midnight stays in the last hour of its day
                var part = hour === slots.length - 1 ? left : Math.min(left, 3600 - offset)
                kind.values[hour] += part
                left -= part
                hour++
                offset = 0
            }
            continue
        }
        for (var b = 0; b < slots.length; b++) {
            var slot = slots[b]
            if (unit === "week" ? row.day >= slot.from && row.day <= slot.to : unit === "month" ? String(row.day).slice(0, 7) === slot.key : row.day === slot.key) {
                kind.values[b] += secs
                break
            }
        }
    }
    var names = Object.keys(tasks).map(function (name) { return tasks[name] })
    names.sort(function (a, b) { return b.secs - a.secs || a.title.localeCompare(b.title) })
    return { total: total, focus: total - rest, rest: rest, kinds: kinds.filter(function (k) { return k.secs > 0 }), tasks: names }
}
