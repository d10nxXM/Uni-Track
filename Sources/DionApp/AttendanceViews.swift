#if canImport(SwiftUI)
import SwiftUI
import DionCore

struct AttendanceRoute: Hashable {
    let subjectID: UUID
}

/// Attendance summary on a subject's page.
struct AttendanceSection: View {
    @Environment(AppStore.self) private var store
    @Binding var subject: Subject

    var body: some View {
        let summary = store.data.attendanceSummary(of: subject.id)
        Section {
            LabeledContent("Attended") {
                if let percent = summary.percent {
                    Text("\(summary.present) of \(summary.present + summary.absent) · \(Int(percent.rounded()))%")
                        .foregroundStyle(belowMinimum(percent) ? Color.red : Color.secondary)
                } else {
                    Text("Nothing marked yet")
                }
            }
            if let remaining = summary.remainingAbsences {
                LabeledContent(remaining >= 0 ? "Can still miss" : "Over the limit") {
                    Text(remaining >= 0 ? classes(remaining) : classes(-remaining))
                        .foregroundStyle(remaining > 1 ? Color.secondary : (remaining >= 0 ? Color.orange : Color.red))
                }
            }
            if summary.excused > 0 {
                LabeledContent("Excused", value: classes(summary.excused))
            }
            LabeledContent("Required") {
                HStack(spacing: 2) {
                    TextField("None", value: $subject.attendanceMinimum, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                    if subject.attendanceMinimum != nil { Text("%") }
                }
            }
            NavigationLink(value: AttendanceRoute(subjectID: subject.id)) {
                LabeledContent("All classes", value: summary.unmarked > 0 ? "\(summary.unmarked) not marked" : "")
            }
        } header: {
            Text("Attendance")
        } footer: {
            if subject.attendanceMinimum != nil && store.data.semesterDates(of: subject) == nil {
                Text("Set the semester dates in Uni to see how many classes you can still miss.")
            } else {
                Text("Swipe right on a class in Today to mark it. Excused absences don't count either way.")
            }
        }
    }

    private func belowMinimum(_ percent: Double) -> Bool {
        subject.attendanceMinimum.map { percent < $0 } ?? false
    }

    private func classes(_ n: Int) -> String { n == 1 ? "1 class" : "\(n) classes" }
}

/// Every class of a subject so far, to mark or fix attendance.
struct AttendanceHistoryView: View {
    @Environment(AppStore.self) private var store
    let route: AttendanceRoute

    var body: some View {
        let sessions = store.data.heldClasses(of: route.subjectID)
        List {
            if sessions.isEmpty {
                Text(store.data.subjects.first(where: { $0.id == route.subjectID }).flatMap(store.data.semesterDates(of:)) == nil
                     ? "Set the semester dates in Uni, or mark a class in Today, to see past classes here."
                     : "No classes yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach(sessions) { session in
                let status = store.data.attendanceStatus(of: session)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DayKey.date(session.day)?.dayLabel ?? session.day)
                        Text("\(session.slot.kind.label) · \(session.start.text)–\(session.end.text)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Menu {
                        Picker("Attendance", selection: Binding(
                            get: { status },
                            set: { store.setAttendance($0, for: session) })) {
                            Text("Not marked").tag(Attendance.Status?.none)
                            ForEach(Attendance.Status.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
                        }
                    } label: {
                        if let status {
                            Label(status.label, systemImage: status.symbol)
                                .foregroundStyle(status.color)
                        } else {
                            Text("Mark").foregroundStyle(.tint)
                        }
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button("Present", systemImage: "checkmark") { Motion.commit { store.setAttendance(.present, for: session) } }
                        .tint(.green)
                    Button("Absent", systemImage: "xmark") { Motion.commit { store.setAttendance(.absent, for: session) } }
                        .tint(.red)
                }
            }
        }
        .navigationTitle("Attendance")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
