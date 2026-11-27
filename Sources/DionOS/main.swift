import Foundation
import DionCore

let storage = Storage(fileURL: URL(fileURLWithPath: "data/dionos.json"))
var data = try storage.load()
let cal = Calendar.current

if data.subjects.isEmpty {
    let mreze = Subject(name: "Računarske mreže", parts: [
        GradePart(name: "Kolokvijum 1", maxPoints: 25, earned: 18),
        GradePart(name: "Domaći", maxPoints: 10, earned: 8),
    ])
    data.subjects = [mreze]
    data.deadlines = [
        Deadline(subjectID: mreze.id, title: "Kolokvijum 2",
                 date: cal.date(byAdding: .day, value: 10, to: Date())!, kind: .colloquium)
    ]
    data.notes = [Note(title: "Git komande", body: "git stash, git log --oneline", tags: ["git"])]
    var trening = Habit(name: "Trening")
    trening.toggle(on: cal.date(byAdding: .day, value: -1, to: Date())!)
    trening.toggle()
    data.habits = [trening]
    try storage.save(data)
    print("Napravljeni primjer podaci.\n")
}

for s in data.subjects {
    print("📚 \(s.name): \(s.totalEarned)/\(s.totalMax) bodova, fali do prolaza: \(s.pointsNeededToPass)")
}
for d in data.deadlines {
    print("⏰ \(d.title) za \(d.daysLeft()) dana")
}
for h in data.habits {
    print("🔥 \(h.name): niz od \(h.streak()) dana")
}
print("📝 Bilješki: \(data.notes.count)")
let summary = data.gradeSummary
print("🎓 Prosjek: \(summary.average.map { String(format: "%.2f", $0) } ?? "–"), ECTS: \(summary.ectsEarned)/\(summary.ectsTotal)")