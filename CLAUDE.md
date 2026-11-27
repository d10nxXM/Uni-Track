# DionOS

Lična iOS aplikacija (SwiftUI) samo za moj iPhone. Nemam Mac:
razvijam na Windowsu u WSL Ubuntu-u, u VS Code-u, a na telefon
instaliram preko xtool-a (github.com/xtool-org/xtool).

## Struktura
- Sources/DionCore – modeli i logika, čist Swift bez UI-ja (radi na Linuxu)
- Sources/DionOS – CLI za testiranje logike (`swift run`)
- Podaci se čuvaju lokalno u JSON-u (Storage.swift)

## Pravila
- DionCore ne smije importovati SwiftUI/UIKit, mora se kompajlirati na Linuxu
- Swift 6.4, poštuj strict concurrency (Sendable)
- Poslije izmjena uvijek pokreni `swift build`
- Tabovi aplikacije: Today, Uni, Study, Notes
- Aplikacija mora biti citava na engleskom jeziku
- Ako instalacija na iPhone ne radi, pročitaj SETUP.md
- Plan razvoja i odluke: ROADMAP.md
- Animacije i haptika: koristi Motion / Haptics / .pressable iz Sources/DionApp/Motion.swift (skill apple-design)
- Boje: koristi Theme iz Sources/DionTheme (dijele ga app i widget), ne hardkodiraj nove boje
- Nikad ne dodaji Claude kao autora (Co-Authored-By i sl.) u commitove i PR-ove