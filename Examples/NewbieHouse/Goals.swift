import MotiveEngine
import MotiveEngineSWAF

/// NewbieHouse's game policy for wants, fears, and lifetime goals.
///
/// One shared `AspirationState` per Sim holds the board, memories, aspiration
/// meter, reward points, and selected lifetime goal. This type decides which
/// catalog entries the example uses and turns relationship milestones into
/// game events and memories; SWAF itself never learns about friendships.
struct Goals {
    /// Output from one goal operation.
    struct Update {
        /// Lines the example prints in step order.
        var lines: [String] = []

        /// Session commands that apply fulfillment buffs next step.
        var commands: [SimulationCommand] = []
    }

    private enum Content {
        static let friendWant = "make-a-friend"
        static let bestFriendWant = "make-a-best-friend"
        static let chatWant = "chat-with-a-friend"
        static let boredomFear = "bored"
        static let lifetimeGoal = "best-friend-goal"
        static let stageTag = "stage:adult"
        static let familyTag = "aspiration:family"
        static let fulfillmentBuff = "fulfilled"
    }

    private static let aspirationDecayPerSecond = 0.02

    private let catalog: WantFearCatalog
    private let labels: Labels
    private let lifetimeWantID: LifetimeWantID
    private var states: [SimID: AspirationState]
    private var nextMemoryNumber = 1

    /// Creates one shared goal state per Sim.
    ///
    /// The example expects exactly two Sims so each friendship goal can target
    /// the other Sim.
    ///
    /// - Throws: ``NewbieHouseError`` for a missing catalog entry or an
    ///   unsupported Sim count, or ``AspirationError`` and
    ///   ``LifetimeWantError`` for invalid state.
    init(catalog: WantFearCatalog, labels: Labels, simIDs: [SimID]) throws {
        guard simIDs.count == 2 else {
            throw NewbieHouseError.unsupportedSimCount(simIDs.count)
        }
        let profile = try AspirationProfile(
            tags: [try Self.tag(Content.stageTag), try Self.tag(Content.familyTag)],
            wantSlots: 2,
            fearSlots: 1,
            lockLimit: 1,
            tracksAspiration: true,
            allowsNegativeRewardPoints: true,
            requiresPromise: false,
            fulfillmentBuff: try TimedBuff(
                id: try Self.buffID(Content.fulfillmentBuff),
                signals: [MotiveSignal(motiveType: .fun, strengthPerSecond: 0.5)],
                durationSeconds: 30
            )
        )

        let friendWant = try Self.wantFearID(Content.friendWant)
        let bestFriendWant = try Self.wantFearID(Content.bestFriendWant)
        let chatWant = try Self.wantFearID(Content.chatWant)
        let boredomFear = try Self.wantFearID(Content.boredomFear)
        for definitionID in [friendWant, bestFriendWant, chatWant, boredomFear] {
            guard catalog.definition(for: definitionID) != nil else {
                throw NewbieHouseError.missingSWAFDefinition(definitionID.rawValue)
            }
        }
        let lifetimeWantID = try Self.lifetimeWantID(Content.lifetimeGoal)
        guard catalog.lifetimeWantDefinition(for: lifetimeWantID) != nil else {
            throw NewbieHouseError.missingSWAFDefinition(lifetimeWantID.rawValue)
        }

        self.catalog = catalog
        self.labels = labels
        self.lifetimeWantID = lifetimeWantID

        var states: [SimID: AspirationState] = [:]
        for (index, simID) in simIDs.enumerated() {
            guard let otherSimID = simIDs.first(where: { $0 != simID }) else {
                throw NewbieHouseError.missingSim(simID.rawValue)
            }
            var state = try AspirationState(
                simID: simID,
                profile: profile,
                wants: [
                    WantFearSlot(definitionID: friendWant, target: .sim(otherSimID)),
                    WantFearSlot(definitionID: bestFriendWant, target: .sim(otherSimID)),
                ],
                fears: [WantFearSlot(definitionID: boredomFear)],
                aspiration: 50,
                rewardPoints: 0,
                seed: UInt64(index + 1)
            )
            state = try LifetimeWantSystem.select(
                lifetimeWantID,
                target: .sim(otherSimID),
                for: state,
                catalog: catalog
            ).state
            states[simID] = state
        }
        self.states = states
    }

    /// Ages the aspiration meter and fulfills entries triggered by this step's
    /// events or current motives.
    ///
    /// - Throws: ``NewbieHouseError/missingSim(_:)`` for a Sim without goal
    ///   state, or a SWAF operation error.
    mutating func observe(
        events: [SimulationEvent],
        sims: [SimStateData],
        overSeconds elapsedSeconds: Double
    ) throws -> Update {
        var update = Update()
        let simsByID = Dictionary(uniqueKeysWithValues: sims.map { ($0.id, $0) })
        for simID in states.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let state = states[simID], let sim = simsByID[simID] else {
                throw NewbieHouseError.missingSim(simID.rawValue)
            }
            let decayed = try AspirationSystem.decay(
                state,
                ratePerSecond: Self.aspirationDecayPerSecond,
                overSeconds: elapsedSeconds
            )
            let result = try AspirationSystem.observe(
                decayed,
                events: events,
                catalog: catalog,
                motives: sim.motives
            )
            states[simID] = result.state
            update.commands += result.commands
            update.lines += result.events.map(describe)
        }
        return update
    }

    /// Records a milestone memory, reports the milestone event, and fulfills
    /// any matching wants or fears for the Sim whose relationship changed.
    ///
    /// - Throws: ``NewbieHouseError/missingSim(_:)`` for a Sim without goal
    ///   state, or a SWAF operation error.
    mutating func report(_ milestone: SocialMilestone, sims: [SimStateData]) throws -> Update {
        guard var state = states[milestone.fromSimID] else {
            throw NewbieHouseError.missingSim(milestone.fromSimID.rawValue)
        }
        guard let sim = sims.first(where: { $0.id == milestone.fromSimID }) else {
            throw NewbieHouseError.missingSim(milestone.fromSimID.rawValue)
        }
        var update = Update()
        let eventID = try Self.gameEventID(milestone.eventID)

        if milestone.recordsMemory {
            let memory = SWAFMemory(
                id: try Self.memoryID("milestone-\(nextMemoryNumber)"),
                eventID: eventID,
                relatedSimIDs: [milestone.toSimID]
            )
            nextMemoryNumber += 1
            let recorded = try LifetimeWantSystem.recordMemory(memory, in: state, catalog: catalog)
            state = recorded.state
            update.lines.append(
                "\(labels.name(of: milestone.fromSimID)) remembers "
                    + "\(milestone.memoryPhrase) \(labels.name(of: milestone.toSimID))"
            )
            update.lines += recorded.events.map(describe)
        }

        let reported = try AspirationSystem.report(
            eventID,
            to: state,
            target: .sim(milestone.toSimID),
            catalog: catalog,
            motives: sim.motives
        )
        state = reported.state
        update.lines += reported.events.map(describe)
        update.commands += reported.commands
        states[milestone.fromSimID] = state
        return update
    }

    /// The example's opening board summary.
    func boardLines(_ snapshot: SimulationSnapshot) throws -> [String] {
        var lines = ["Wants and fears:"]
        for sim in snapshot.sims {
            guard let state = states[sim.id] else {
                continue
            }
            let wants = state.wants.map(entryLabel).joined(separator: ", ")
            let fears = state.fears.map(entryLabel).joined(separator: ", ")
            lines.append(
                "  \(labels.name(of: sim.id)): wants \(wants.isEmpty ? "none" : wants); "
                    + "fears \(fears.isEmpty ? "none" : fears)"
            )
            if let goal = try goalLine(state) {
                lines.append("  \(labels.name(of: sim.id)) \(goal)")
            }
        }
        return lines
    }

    /// The board and score for each Sim at a summary interval.
    func statusLines(_ snapshot: SimulationSnapshot) throws -> [String] {
        var lines: [String] = []
        for sim in snapshot.sims {
            guard let state = states[sim.id] else {
                continue
            }
            lines.append(
                "  \(labels.name(of: sim.id)): aspiration \(Narrator.format(state.aspiration)), "
                    + "reward points \(state.rewardPoints)"
            )
            let wants = state.wants.map(entryLabel)
            if !wants.isEmpty {
                lines.append("    wants: \(wants.joined(separator: ", "))")
            }
            let fears = state.fears.map(entryLabel)
            if !fears.isEmpty {
                lines.append("    fears: \(fears.joined(separator: ", "))")
            }
            if let goal = try goalLine(state) {
                lines.append("    \(goal)")
            }
        }
        return lines
    }

    // MARK: - Formatting

    private func entryLabel(_ slot: WantFearSlot) -> String {
        let name = wantFearName(slot.definitionID)
        switch slot.target {
        case let .sim(simID):
            return "\(name) (\(labels.name(of: simID)))"
        case let .item(itemID):
            return "\(name) (\(labels.name(of: itemID)))"
        case nil:
            return name
        }
    }

    private func wantFearName(_ id: WantFearID) -> String {
        catalog.definition(for: id)?.name ?? id.rawValue
    }

    private func goalLine(_ state: AspirationState) throws -> String? {
        guard let progress = try LifetimeWantSystem.progress(of: state, catalog: catalog) else {
            return nil
        }
        let definition = catalog.lifetimeWantDefinition(for: progress.definitionID)
        let name = definition?.name ?? progress.definitionID.rawValue
        var line = "lifetime goal: \(name)"
        if let selection = state.lifetimeWant {
            switch selection.target {
            case let .sim(simID):
                line += " (with \(labels.name(of: simID)))"
            case let .item(itemID):
                line += " (\(labels.name(of: itemID)))"
            case nil:
                break
            }
        }
        return "\(line), \(progress.matchingMemoryCount)/\(progress.requiredMemoryCount)"
    }

    private func describe(_ event: AspirationEvent) -> String {
        switch event {
        case let .boardRerolled(simID):
            return "\(labels.name(of: simID)) rerolls wants and fears"
        case let .offerExpired(simID, wantFearID):
            return
                "\(labels.name(of: simID)) loses the offer \"\(wantFearName(wantFearID))\""
        case let .wantFulfilled(simID, wantFearID, aspirationChange, rewardPointChange):
            return
                "\(labels.name(of: simID)) fulfills \"\(wantFearName(wantFearID))\" "
                + "(\(Self.signed(rewardPointChange)) points, "
                + "\(Self.signed(aspirationChange)) aspiration)"
        case let .fearRealized(simID, wantFearID, aspirationChange, rewardPointChange):
            return
                "\(labels.name(of: simID)) realizes \"\(wantFearName(wantFearID))\" "
                + "(\(Self.signed(rewardPointChange)) points, "
                + "\(Self.signed(aspirationChange)) aspiration)"
        }
    }

    private func describe(_ event: LifetimeWantEvent) -> String {
        switch event {
        case let .completed(simID, lifetimeWantID):
            let name = catalog.lifetimeWantDefinition(for: lifetimeWantID)?.name
                ?? lifetimeWantID.rawValue
            return "\(labels.name(of: simID)) completes the lifetime goal \"\(name)\""
        }
    }

    private static func signed(_ value: Int) -> String {
        value < 0 ? "\(value)" : "+\(value)"
    }

    private static func signed(_ value: Double) -> String {
        let formatted = Narrator.format(value)
        return formatted.hasPrefix("-") ? formatted : "+\(formatted)"
    }

    // MARK: - Identifiers

    private static func wantFearID(_ rawValue: String) throws -> WantFearID {
        guard let id = WantFearID(rawValue) else {
            throw NewbieHouseError.invalidIdentifier(rawValue)
        }
        return id
    }

    private static func lifetimeWantID(_ rawValue: String) throws -> LifetimeWantID {
        guard let id = LifetimeWantID(rawValue) else {
            throw NewbieHouseError.invalidIdentifier(rawValue)
        }
        return id
    }

    private static func gameEventID(_ rawValue: String) throws -> GameEventID {
        guard let id = GameEventID(rawValue) else {
            throw NewbieHouseError.invalidIdentifier(rawValue)
        }
        return id
    }

    private static func tag(_ rawValue: String) throws -> SWAFTag {
        guard let tag = SWAFTag(rawValue) else {
            throw NewbieHouseError.invalidIdentifier(rawValue)
        }
        return tag
    }

    private static func buffID(_ rawValue: String) throws -> BuffID {
        guard let id = BuffID(rawValue) else {
            throw NewbieHouseError.invalidIdentifier(rawValue)
        }
        return id
    }

    private static func memoryID(_ rawValue: String) throws -> MemoryID {
        guard let id = MemoryID(rawValue) else {
            throw NewbieHouseError.invalidIdentifier(rawValue)
        }
        return id
    }
}
