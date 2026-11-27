# DionOS Roadmap

Planned from an interview on 2026-11-27. Build phases in order; tick items off as they land.

## What the app is for
- Used **during classes**, for **quick capture**, and for **reminders** (e.g. a class got moved).
- **Today** = a calendar-style timeline of the day: classes (from the Uni timetable), own plans,
  reminders, to-dos, deadlines and habits, plus a week overview.
- **Uni** = weekly timetable, points per subject, grades, ECTS and average.
- **Notes** = both quick notes and lecture notes linked to a subject.

## Decisions
| Topic | Decision |
|---|---|
| Timetable | Same every week. A subject has several slots (lecture, practical, lab), each with its own weekday, time and room. |
| Semester | Has a start and end date; no classes are shown outside it. |
| Class changes | Both: one-off change for a single date (cancelled / moved time / moved room), and editing the slot for permanent changes. |
| Own items | Plans/events (start–end), reminders (a point in time, with notification), to-dos (a day, no time, checkbox). |
| Notifications | Reminders at their time. Deadlines 1 week, 3 days, 1 day before, and on the morning of. No class notifications. |
| Passing | 50 points everywhere. |
| Point split | Different per subject: each subject defines its own categories (midterms, final, homework, attendance…) with a max. |
| Grade scale | 50–59 = 6, 60–69 = 7, 70–79 = 8, 80–89 = 9, 90–100 = 10, same for all subjects. |
| Average | Grades 6–10, weighted by ECTS. |

## Phase 1 — Timetable + Today timeline  ← done 2026-11-27, works on the phone
- [x] DionCore models: `Semester`, `ClassSlot` (kind, weekday, start/end time, room; stored on `Subject.slots`),
      `ClassChange` (slot + day → cancelled, or new day/time/room, plus a note).
- [x] DionCore logic: `AppData.classes(on:)` (changes applied, cancelled ones kept and marked),
      `deadlines(on:)`. Tested on Linux.
- [x] Saved data stays loadable: `AppData` and `Subject` decode new fields as optional.
- [x] Uni tab: semester dates; timetable per subject (add/edit/delete classes).
- [x] Today tab: week strip, classes as a time list (tap a class → cancel / change just that one),
      deadlines and habits for the selected day.
- [x] Test target `DionCoreTests` (`swift test`).
- [x] Hour-grid view of the day: Schedule header switches List / Grid (remembered). Classes and plans as blocks
  (side by side when they overlap), reminders as markers, red line for now; tap opens the same sheets (built 2026-11-27, testing on the phone).

## Phase 2 — Own items + notifications  ← built 2026-11-27, testing on the phone
- [x] Models: `Event` (start–end), `Reminder` (date/time, done), `Todo` (day, done).
- [x] Quick-add on Today (+ menu → plan / reminder / to-do).
- [x] Timeline (`AppData.agenda(on:)`) merges classes, plans and reminders by time; to-dos as a
      checklist for the day; unfinished to-dos from earlier days carry over to today.
- [x] Local notifications (`AppData.notificationPlan`): reminders at their time; deadlines at
      −7d, −3d, −1d (18:00) and 08:00 on the day. All rescheduled after every change and when
      the app opens; the nearest 60 are kept (iOS max is 64).

## Phase 3 — Subjects: grade parts, notes, grades  ← built 2026-11-27, testing on the phone
Designed 2026-11-27. The grade breakdown is entered at the start of the semester (the professor
announces it); points are filled in later when results come back.

**Models**
- `StudyNotes`: free `text` (syllabus, what's covered) + `topics: [Topic]` (title, done) as a learn-checklist.
- `GradePart`: `name`, `maxPoints` (required); `earned: Double?` (nil = not graded yet);
  `minPoints: Double?`; `date: Date?`; `notes: StudyNotes`; `items: [GradeItem]`.
  With items, the part's points = sum of item points, capped at `maxPoints`.
- `GradeItem` (sub-item, e.g. Homework 1–5): `name`, `maxPoints`, `earned: Double?`, `date: Date?`.
- `Subject` gets `notes: StudyNotes` and `parts: [GradePart]` (replaces `scores`).

**Tasks**
- [x] Models + logic in DionCore (`Grades.swift`), with tests.
- [x] Migration: existing `ScoreItem`s become graded `GradePart`s; separate `Deadline`s stay as they are.
- [x] Subject page: parts list (earned / max, or "not graded"), edit breakdown, enter points later,
      sub-items, subject notes + topic checklist; part page with its own notes + checklist.
- [x] Summary per subject: earned, lost (graded parts), still open, needed to pass (50),
      best/worst reachable grade on the 50/60/70/80/90 scale, status (passed / still possible / can't pass).
- [x] Warnings: part's minimum can't be reached anymore; parts don't add up to 100.
- [x] Dated parts and sub-items appear on Today as deadlines and get deadline notifications
      (`AppData.dueItems`), until they have points.
- [x] ECTS and final grade (6–10) per subject, with a "use grade from points" shortcut; Overview on the Uni tab
  with the ECTS-weighted average, ECTS earned / total and passed subjects (built 2026-11-27, testing on the phone).

## Phase 4 — Notes (built 2026-11-27, testing on the phone)
- [x] Optional subject link on a note; filter notes by subject; show a subject's notes on its page ("Lecture notes").
- [x] Markdown rendering (headings, lists, checklists, quotes, code) for longer lecture notes.
  Notes open in Preview if they have text; checklist items can be ticked there. Edit/Preview button in the toolbar.
- Deleting a subject keeps its notes, they just lose the link.

## Phase 5 — Polish (built 2026-11-27, testing on the phone)
- [x] Home-screen name "DionOS" instead of "DionApp" (`Info.plist` → `CFBundleDisplayName`, set in xtool.yml).
- [x] App icon: `Resources/AppIcon.png`, drawn by `python3 Tools/make-icon.py` (edit colors there and rerun).
- [x] Week overview screen: Today → calendar button. Classes, plans, reminders, deadlines and open to-dos
  per day, plus classes / hours in class / deadlines for the week. Tapping a day opens it on Today.

## Phase 6 — Backup, attendance, widget
- [x] Backup: Uni tab → Backup. Export writes all data as one JSON file (Files / iCloud Drive), import replaces
  everything after a confirmation and keeps the old file as `dionos-before-import.json`. The app's folder is
  also visible in the Files app (On My iPhone → DionOS). (built 2026-11-27, testing on the phone)
- [x] Attendance: swipe right on a class in Today (Present / Absent), or set it in the class sheet
  (Present / Absent / Excused). Subject page → Attendance: percentage, required %, "can still miss N"
  (needs semester dates), and a list of all past classes to fix marks. Marks stay with a class when it's moved.
  (built 2026-11-27, testing on the phone)
- [x] Home-screen and lock-screen widget (small, medium, lock-screen rectangle and inline): the current or
  next class/plan/reminder, deadlines in the next 2 weeks, open to-dos. The app writes a copy of its data
  to the app group folder (`widget.json`) after every change; the widget refreshes when classes start/end.
  (built 2026-11-27, testing on the phone)

## Phase 7 — During the semester
- [x] "What do I need?" on a subject: pick a grade 6–10, see the points needed on each open part
  (same share of every open part, never below a part's minimum). (built 2026-11-27, testing on the phone)
- [x] Note per class session: swipe left on a class in Today → Notes, or "Write notes for this class" in the
  class sheet. Titled e.g. "Networks – Lecture, 30 Nov", linked to the subject; class rows show a note icon.
  Untouched class notes are thrown away. (built 2026-11-27, testing on the phone)

## Phase 8 — Semester setup flow
- [x] Guided setup (full screen) from "Set up your semester" on Today / Uni: semester dates (prefilled
  Oct–Jan or Feb–Jun) → subjects → timetable per subject (new class copies the last one) → ECTS, attendance %
  and grade parts per subject ("Fill in later") → reminders permission screen → summary with a week preview.
  Saved as you go; the prompt says "Continue setup" or "Start a new semester" when that fits.
- [x] Uni → + uses the same steps for one subject (name → classes → details) instead of a name-only alert.
- [x] No notification prompt on launch anymore: asked in setup, or the first time a reminder, deadline or
  dated grade part is saved. If denied, the setup step links to Settings.
- Decided: starting a new semester keeps old subjects (no archive yet; semester history is a later idea).
  (built 2026-11-27, not checked on a device or simulator yet)

## Phase 9 — Motion and feedback (apple-design skill)
- [x] Shared `Motion` (no-overshoot spring), `Haptics` and `.pressable` button style in `Motion.swift`.
- [x] Check marks (to-dos, reminders, habits, topics, note checklists, attendance) swap with the system
  replace effect; light haptic only when something gets completed or attendance is marked.
- [x] Week strip: highlight slides between days, weeks push in from the side they come from, selection haptic.
- [x] Custom buttons (grid blocks, week days, setup row, checklists) respond on touch-down.
- [x] List/Grid switch, adding to-dos and Today button animate; habit streak and topic count roll.
- [x] Reduce Motion: no scaling, slides become cross-fades.
  (built 2026-11-27, not checked on a device yet)

## Phase 10 — Color
- [x] `DionTheme` target shared by app and widget: indigo accent (from the icon), teal for plans, amber for
  reminders and habits, subject palette, urgency colors; light and dark values for custom colors.
- [x] Today: sky gradient that follows the time of day, greeting + date, colored count chips, section headers
  with colored symbols, class/plan/reminder rows tinted with their color, countdown chips for deadlines.
- [x] Uni: subject letter badges, each subject page tinted with its color, average in indigo.
- [x] Notes, hour grid, week view and widget use the same colors; widget background has a light indigo wash.
- [x] Every tab has its own wash (`WashBackground` in DionTheme): Today the time-of-day sky, Uni indigo→purple,
  Notes teal→lime; a subject's page and its notes use the subject's color. Uni: colored section headers,
  Overview as three stat tiles, subject rows tinted. Notes: rows tinted by subject, tags as colored chips.
- [x] Subject badges show the initials of each word ("Programski Jezici" → PJ, max 3 letters).
  (built 2026-11-27, not checked on a device yet)

## Phase 11 — Study tab
- [x] New tab (Today, Uni, Study, Notes). Focus timer: subject + 25/50/90 min, ring with time left, keeps
  running when the app is closed (saved in the data), notification at the end, overtime counts, Finish saves
  the real time, Cancel asks first.
- [x] Coming up: exams / midterms / deadlines in the next 6 weeks with countdown, topic progress, minutes
  studied in 30 days and a Focus button.
- [x] This week: total, streak, a bar per subject. Sessions list (swipe to delete) and "Add session" by hand.
- Deleting a subject keeps its study time as general study.
- Later: Live Activity for the running timer; widget showing the timer.
  (built 2026-11-27, not checked on a device yet)

## Phase 12 — Semesters
- [x] Uni top level: overall average (all semesters), current semester, past semesters, backup. Tapping a
  semester opens its page: its average/ECTS, dates, subjects, Finish (current) or Reopen / Delete (finished).
- [x] Named "5th semester · Winter 2026/27": number set by you, season from the dates (Aug–Jan winter).
- [x] Finish semester (confirmation): its classes, deadlines and exams leave Today, Study and the widget;
  subjects, grades, notes, attendance stay. Unpassed subjects stay in the finished semester (decided).
- [x] Then "Start the 6th semester" runs the setup with the next number and dates counted on.
- [x] Add past semesters (number, suggested dates) with subjects' ECTS and final grades for the overall average.
- [x] Older data becomes one current semester without a number; Uni asks "Which semester is this?" once.
  (built 2026-11-27, not checked on a device yet)

## Technical notes
- **Saved data must keep loading.** `AppData` uses synthesized `Codable`, so adding a new field makes
  old `dionos.json` files fail to decode. Before adding fields, give the models a custom `init(from:)`
  that uses `decodeIfPresent` with defaults. The app refuses to save after a failed load, so data isn't lost,
  but the app would start empty.
- Keep all date/agenda logic in DionCore so it can be tested with `swift test` on Linux; the SwiftUI
  code can only be checked with `xtool dev build`.
