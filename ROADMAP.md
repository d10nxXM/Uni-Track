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

## Phase 1 — Timetable + Today timeline  ← next
- [ ] DionCore models: `Semester`, `ClassSlot` (subject, kind, weekday, start/end time, room),
      `ClassChange` (slot + date → cancelled, or new time/room).
- [ ] DionCore logic: `agenda(for: date)` → the day's items sorted by time
      (classes after applying changes, deadlines, habits). Pure Swift, tested on Linux.
- [ ] Uni tab: semester dates; timetable editor per subject (add/edit/delete slots);
      one-off change for a single date.
- [ ] Today tab: timeline of today (time column, class blocks with room and kind),
      deadlines and habits; a week strip to jump to other days.
- [ ] Test target for DionCore (`swift test`).

## Phase 2 — Own items + notifications
- [ ] Models: `Event` (start–end), `Reminder` (date/time, done), `Todo` (day, done).
- [ ] Quick-add on Today (one button → choose plan / reminder / to-do).
- [ ] Show them on the timeline; to-dos as a checklist for the day.
- [ ] Local notifications: reminders at their time; deadlines at −7d, −3d, −1d, and the morning of.
      Reschedule all on every change (iOS keeps max 64 pending, so schedule the nearest ones first).

## Phase 3 — Grades and points
- [ ] Subject: ECTS, final grade (6–10, optional), point categories with max (e.g. Midterms 40, Final 40, Homework 10, Attendance 10).
- [ ] Score items belong to a category; show earned / max per category.
- [ ] Predicted grade from total points using the 50/60/70/80/90 scale; points needed for the next grade.
- [ ] ECTS-weighted average and total ECTS on the Uni tab.

## Phase 4 — Notes
- [ ] Optional subject link on a note; filter notes by subject; show a subject's notes on its page.
- [ ] Markdown rendering (headings, lists, code) for longer lecture notes.

## Phase 5 — Polish
- [ ] Home-screen name "DionOS" instead of "DionApp".
- [ ] App icon.
- [ ] Week overview screen.

## Technical notes
- **Saved data must keep loading.** `AppData` uses synthesized `Codable`, so adding a new field makes
  old `dionos.json` files fail to decode. Before adding fields, give the models a custom `init(from:)`
  that uses `decodeIfPresent` with defaults. The app refuses to save after a failed load, so data isn't lost,
  but the app would start empty.
- Keep all date/agenda logic in DionCore so it can be tested with `swift test` on Linux; the SwiftUI
  code can only be checked with `xtool dev build`.
