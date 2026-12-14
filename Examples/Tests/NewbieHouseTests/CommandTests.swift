import Testing
@testable import NewbieHouse

/// Checks the command line the example's entry point accepts.
struct CommandTests {
    @Test func defaultsToBundledContent() throws {
        let command = try NewbieHouse.parse([])

        #expect(!command.loadsBrokenMod)
        #expect(command.lot == nil)
        #expect(command.extraPackFolders.isEmpty)
    }

    @Test func parsesOptionsAndPackFolders() throws {
        let command = try NewbieHouse.parse([
            "--broken-mod",
            "--lot",
            "my-lot.xml",
            "mod-a",
            "mod-b",
        ])

        #expect(command.loadsBrokenMod)
        #expect(command.lot == "my-lot.xml")
        #expect(command.extraPackFolders == ["mod-a", "mod-b"])
    }

    @Test func separatorsAllowPackFoldersThatStartWithADash() throws {
        let command = try NewbieHouse.parse(["--lot", "my-lot.xml", "--", "--odd-pack"])

        #expect(command.lot == "my-lot.xml")
        #expect(command.extraPackFolders == ["--odd-pack"])
    }

    @Test func rejectsAnUnknownOption() {
        #expect(throws: (any Error).self) {
            try NewbieHouse.parse(["--not-an-option"])
        }
    }

    @Test func rejectsAMissingLotValue() {
        #expect(throws: (any Error).self) {
            try NewbieHouse.parse(["--lot"])
        }
    }
}
