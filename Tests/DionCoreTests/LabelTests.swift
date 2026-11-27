import Testing
@testable import DionCore

@Test func subjectInitials() {
    #expect(initials("Programski Jezici") == "PJ")
    #expect(initials("Matematika") == "M")
    #expect(initials("Uvod u računarske mreže") == "URM")
    #expect(initials("Matematika 1") == "M1")
    #expect(initials("Baze podataka i informacioni sistemi") == "BPI") // at most 3
    #expect(initials("  operativni   sistemi ") == "OS")
    #expect(initials("Objektno-orijentisano programiranje") == "OOP")
    #expect(initials("IT") == "IT")                                   // only short words: keep the word
    #expect(initials("") == "")
}
