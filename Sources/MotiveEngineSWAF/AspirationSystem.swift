import MotiveEngine

/// A fact reported by the aspiration system.
public enum AspirationEvent: Equatable, Sendable {
    /// Every unlocked slot was rerolled.
    case boardRerolled(simID: SimID)

    /// An unlocked entry reached the profile's offer lifetime and was removed.
    case offerExpired(simID: SimID, wantFearID: WantFearID)

    /// A want was fulfilled. Changes are the amounts actually applied.
    case wantFulfilled(
        simID: SimID,
        wantFearID: WantFearID,
        aspirationChange: Double,
        rewardPointChange: Int
    )

    /// A fear was realized. Changes are the amounts actually applied.
    case fearRealized(
        simID: SimID,
        wantFearID: WantFearID,
        aspirationChange: Double,
        rewardPointChange: Int
    )
}

/// The state and ordered events produced by one aspiration operation.
public struct AspirationUpdate: Equatable, Sendable {
    /// The resulting aspiration state.
    public let state: AspirationState

    /// Facts produced by the operation, in order.
    public let events: [AspirationEvent]

    /// Timed buffs to start on the Sim, such as the profile's fulfillment buff.
    ///
    /// The aspiration system never changes simulation state. Pass `commands`
    /// to the next `SimulationSession.step` to apply these.
    public let grantedBuffs: [TimedBuff]

    init(state: AspirationState, events: [AspirationEvent], grantedBuffs: [TimedBuff] = []) {
        self.state = state
        self.events = events
        self.grantedBuffs = grantedBuffs
    }

    /// Session commands that apply `grantedBuffs` to the Sim.
    public var commands: [SimulationCommand] {
        grantedBuffs.map { .applyBuff(simID: state.simID, buff: $0) }
    }
}

/// Pure operations over one Sim's wants and fears.
///
/// The system reads motives and simulation events but never changes them.
/// Every operation returns a new state; on error, nothing changes.
public enum AspirationSystem {
    /// Rerolls every unlocked slot.
    ///
    /// Locked entries keep their positions and are kept even when the
    /// profile has fewer slots than locked entries. Remaining slots are
    /// filled by weighted draws without repeats, using each definition's
    /// `rollWeight`. Slots stay empty when no eligible entries remain.
    public static func reroll(
        _ state: AspirationState,
        catalog: WantFearCatalog,
        motives: MotiveLevels
    ) throws -> AspirationUpdate {
        var next = state
        for kind in [WantFearKind.want, .fear] {
            let locked = state.slots(for: kind).filter(\.isLocked)
            for slot in locked {
                _ = try definition(for: slot, of: kind, in: catalog)
            }
            var slots = locked
            let capacity = kind == .want ? state.profile.wantSlots : state.profile.fearSlots
            while slots.count < capacity,
                  let rolled = roll(kind, excluding: slots, in: &next, catalog: catalog, motives: motives)
            {
                slots.append(WantFearSlot(definitionID: rolled))
            }
            next.setSlots(slots, for: kind)
        }
        return AspirationUpdate(state: next, events: [.boardRerolled(simID: state.simID)])
    }

    /// Fulfills entries triggered by simulation events or current motives.
    ///
    /// Interaction triggers match `actionChanged` events for this Sim whose
    /// action completed. Motive triggers compare against `motives`, the
    /// Sim's current levels. Each fulfilled slot is rerolled once, and never
    /// to the entry that was just fulfilled. When the profile requires
    /// promises, only promised entries are fulfilled.
    public static func observe(
        _ state: AspirationState,
        events: [SimulationEvent],
        catalog: WantFearCatalog,
        motives: MotiveLevels
    ) throws -> AspirationUpdate {
        let completedOffers = events.compactMap { event -> InteractionOffer? in
            guard case let .actionChanged(simID, action) = event,
                  simID == state.simID,
                  action.status == .completed
            else {
                return nil
            }
            return action.offer
        }

        return try fulfill(state, catalog: catalog, motives: motives) { definition, slot in
            switch definition.trigger {
            case .gameEvent:
                return false
            case let .interactionCompleted(itemDefinitionID, interactionDefinitionID):
                return completedOffers.contains { offer in
                    let matchesTarget: Bool
                    switch slot.target {
                    case nil:
                        matchesTarget = true
                    case let .item(itemInstanceID):
                        matchesTarget = itemInstanceID == offer.itemInstanceID
                    case .sim:
                        matchesTarget = false
                    }
                    return matchesTarget
                        && (itemDefinitionID.map { $0 == offer.itemDefinitionID } ?? true)
                        && (interactionDefinitionID.map { $0 == offer.interactionDefinitionID } ?? true)
                }
            case let .motiveBelow(motiveType, level):
                return motives.level(for: motiveType) < level
            }
        }
    }

    /// Adds a notable game-reported fact to one Sim's memory history.
    ///
    /// Memories are kept in report order. The same occurrence ID can be used
    /// in another Sim's history, but not twice in this one.
    ///
    /// - Throws: ``SWAFMemoryError/duplicateID(_:)`` if this history already
    ///   contains the memory's occurrence ID.
    public static func recordMemory(
        _ memory: SWAFMemory,
        in state: AspirationState
    ) throws -> AspirationState {
        guard !state.containsMemory(withID: memory.id) else {
            throw SWAFMemoryError.duplicateID(memory.id)
        }
        var next = state
        next.appendMemory(memory)
        return next
    }

    /// Fulfills entries triggered by a game-reported event.
    ///
    /// Untargeted entries match regardless of `target`. A targeted entry
    /// matches only when `target` is the same Sim or item.
    public static func report(
        _ gameEvent: GameEventID,
        to state: AspirationState,
        target: WantFearTarget? = nil,
        catalog: WantFearCatalog,
        motives: MotiveLevels
    ) throws -> AspirationUpdate {
        try fulfill(state, catalog: catalog, motives: motives) { definition, slot in
            guard definition.trigger == .gameEvent(gameEvent) else {
                return false
            }
            guard let slotTarget = slot.target else {
                return true
            }
            return slotTarget == target
        }
    }

    /// Fulfills one entry on the board regardless of its trigger.
    ///
    /// When the profile requires promises, an unpromised entry is left
    /// unchanged.
    ///
    /// - Throws: `AspirationError.notOnBoard` if the entry is not shown.
    public static func fulfill(
        _ id: WantFearID,
        in state: AspirationState,
        catalog: WantFearCatalog,
        motives: MotiveLevels
    ) throws -> AspirationUpdate {
        guard (state.wants + state.fears).contains(where: { $0.definitionID == id }) else {
            throw AspirationError.notOnBoard(id)
        }
        return try fulfill(state, catalog: catalog, motives: motives) { definition, _ in
            definition.id == id
        }
    }

    /// Locks an entry so rerolls keep it until it is fulfilled.
    ///
    /// Locking an already locked entry changes nothing.
    ///
    /// - Throws: `AspirationError.notOnBoard` or `.lockLimitReached`.
    public static func lock(_ id: WantFearID, in state: AspirationState) throws -> AspirationState {
        try setLock(true, on: id, in: state)
    }

    /// Unlocks an entry so the next reroll can replace it.
    ///
    /// - Throws: `AspirationError.notOnBoard` if the entry is not shown.
    public static func unlock(_ id: WantFearID, in state: AspirationState) throws -> AspirationState {
        try setLock(false, on: id, in: state)
    }

    /// Sets or clears the target of an entry on the Sim's board.
    ///
    /// Game-event triggers can target a Sim or item. Completed-interaction
    /// triggers can target an item instance. Motive triggers cannot be
    /// targeted. Passing `nil` clears an existing target.
    ///
    /// - Throws: `AspirationError.notOnBoard`, `.missingDefinition`, or
    ///   `.kindMismatch`, or ``WantFearTargetError/incompatibleTarget(wantFearID:target:)``.
    public static func setTarget(
        _ target: WantFearTarget?,
        for id: WantFearID,
        in state: AspirationState,
        catalog: WantFearCatalog
    ) throws -> AspirationState {
        for kind in [WantFearKind.want, .fear] {
            var slots = state.slots(for: kind)
            guard let index = slots.firstIndex(where: { $0.definitionID == id }) else {
                continue
            }
            let slot = slots[index]
            let definition = try definition(for: slot, of: kind, in: catalog, validatingTarget: false)
            if let target, !supportsTarget(target, for: definition.trigger) {
                throw WantFearTargetError.incompatibleTarget(wantFearID: id, target: target)
            }
            guard slot.target != target else {
                return state
            }
            slots[index] = WantFearSlot(
                definitionID: id,
                isLocked: slot.isLocked,
                ageSeconds: slot.ageSeconds,
                target: target
            )
            var next = state
            next.setSlots(slots, for: kind)
            return next
        }
        throw AspirationError.notOnBoard(id)
    }

    /// Removes an entry, locked or not, leaving its slot empty until the next reroll.
    ///
    /// - Throws: `AspirationError.notOnBoard` if the entry is not shown.
    public static func cancel(_ id: WantFearID, in state: AspirationState) throws -> AspirationState {
        var next = state
        for kind in [WantFearKind.want, .fear] {
            var slots = state.slots(for: kind)
            guard let index = slots.firstIndex(where: { $0.definitionID == id }) else {
                continue
            }
            slots.remove(at: index)
            next.setSlots(slots, for: kind)
            return next
        }
        throw AspirationError.notOnBoard(id)
    }

    /// Ages every entry and removes unlocked entries past the offer lifetime.
    ///
    /// Expired slots stay empty until the next reroll. Without an offer
    /// lifetime, entries only age.
    ///
    /// - Throws: `AspirationError.invalidElapsedTime` for negative or
    ///   non-finite time.
    public static func advance(
        _ state: AspirationState,
        bySeconds elapsedSeconds: Double
    ) throws -> AspirationUpdate {
        guard elapsedSeconds.isFinite, elapsedSeconds >= 0 else {
            throw AspirationError.invalidElapsedTime
        }
        var next = state
        var events: [AspirationEvent] = []
        for kind in [WantFearKind.want, .fear] {
            var slots: [WantFearSlot] = []
            for slot in state.slots(for: kind) {
                let aged = WantFearSlot(
                    definitionID: slot.definitionID,
                    isLocked: slot.isLocked,
                    ageSeconds: slot.ageSeconds + elapsedSeconds,
                    target: slot.target
                )
                if !aged.isLocked,
                   let lifetime = state.profile.offerLifetimeSeconds,
                   aged.ageSeconds >= lifetime
                {
                    events.append(.offerExpired(simID: state.simID, wantFearID: aged.definitionID))
                    continue
                }
                slots.append(aged)
            }
            next.setSlots(slots, for: kind)
        }
        return AspirationUpdate(state: next, events: events)
    }

    /// Lowers aspiration over time. Sims that do not track aspiration are unchanged.
    ///
    /// - Throws: `AspirationError.invalidDecay` for a negative or non-finite
    ///   rate or elapsed time.
    public static func decay(
        _ state: AspirationState,
        ratePerSecond: Double,
        overSeconds elapsedSeconds: Double
    ) throws -> AspirationState {
        guard ratePerSecond.isFinite, ratePerSecond >= 0,
              elapsedSeconds.isFinite, elapsedSeconds >= 0
        else {
            throw AspirationError.invalidDecay
        }
        guard state.profile.tracksAspiration else {
            return state
        }
        var next = state
        next.aspiration = clampedAspiration(state.aspiration - ratePerSecond * elapsedSeconds)
        return next
    }

    // MARK: - Fulfillment

    private static func fulfill(
        _ state: AspirationState,
        catalog: WantFearCatalog,
        motives: MotiveLevels,
        matching isTriggered: (WantFearDefinition, WantFearSlot) -> Bool
    ) throws -> AspirationUpdate {
        var next = state
        var events: [AspirationEvent] = []

        for kind in [WantFearKind.want, .fear] {
            let original = state.slots(for: kind)
            var fulfilledIndices: [Int] = []
            for (index, slot) in original.enumerated() {
                let definition = try definition(for: slot, of: kind, in: catalog)
                guard slot.isLocked || !state.profile.requiresPromise,
                      isTriggered(definition, slot)
                else {
                    continue
                }
                fulfilledIndices.append(index)
                events.append(try apply(definition, from: slot, to: &next, catalog: catalog))
            }

            // Reroll only the fulfilled slots. Entries rolled here are not
            // checked again, and a fulfilled entry is not rolled straight back.
            var slots = original
            for index in fulfilledIndices.reversed() {
                slots.remove(at: index)
            }
            let fulfilled = fulfilledIndices.map { original[$0] }
            for index in fulfilledIndices {
                guard let rolled = roll(
                    kind,
                    excluding: slots + fulfilled,
                    in: &next,
                    catalog: catalog,
                    motives: motives
                ) else {
                    continue
                }
                slots.insert(WantFearSlot(definitionID: rolled), at: min(index, slots.count))
            }
            next.setSlots(slots, for: kind)
        }

        let fulfilledWant = events.contains {
            if case .wantFulfilled = $0 { return true }
            return false
        }
        let grantedBuffs = fulfilledWant ? state.profile.fulfillmentBuff.map { [$0] } ?? [] : []
        return AspirationUpdate(state: next, events: events, grantedBuffs: grantedBuffs)
    }

    private static func apply(
        _ definition: WantFearDefinition,
        from slot: WantFearSlot,
        to state: inout AspirationState,
        catalog: WantFearCatalog
    ) throws -> AspirationEvent {
        guard state.profile.allowsNegativeRewardPoints || state.rewardPoints >= 0 else {
            throw AspirationError.invalidRewardPoints
        }
        let previousAspiration = state.aspiration
        let previousRewardPoints = state.rewardPoints
        let points = definition.rewardPoints
        let aspirationDelta = Double(points)

        switch definition.kind {
        case .want:
            let bonus = try relatedWantBonus(for: definition, slot: slot, in: state, catalog: catalog)
            let (awardedPoints, bonusOverflow) = points.addingReportingOverflow(bonus)
            guard !bonusOverflow else {
                throw AspirationError.rewardPointsOverflow
            }
            let (nextRewardPoints, balanceOverflow) = state.rewardPoints.addingReportingOverflow(awardedPoints)
            guard !balanceOverflow else {
                throw AspirationError.rewardPointsOverflow
            }
            let nextAspiration = state.profile.tracksAspiration
                ? clampedAspiration(state.aspiration + aspirationDelta)
                : state.aspiration
            state.aspiration = nextAspiration
            state.rewardPoints = nextRewardPoints
            return .wantFulfilled(
                simID: state.simID,
                wantFearID: definition.id,
                aspirationChange: state.aspiration - previousAspiration,
                rewardPointChange: state.rewardPoints - previousRewardPoints
            )
        case .fear:
            let nextRewardPoints: Int
            if state.profile.allowsNegativeRewardPoints {
                let (balance, overflow) = state.rewardPoints.subtractingReportingOverflow(points)
                guard !overflow else {
                    throw AspirationError.rewardPointsOverflow
                }
                nextRewardPoints = balance
            } else {
                nextRewardPoints = max(0, state.rewardPoints - points)
            }
            let nextAspiration = state.profile.tracksAspiration
                ? clampedAspiration(state.aspiration - aspirationDelta)
                : state.aspiration
            state.aspiration = nextAspiration
            state.rewardPoints = nextRewardPoints
            return .fearRealized(
                simID: state.simID,
                wantFearID: definition.id,
                aspirationChange: state.aspiration - previousAspiration,
                rewardPointChange: state.rewardPoints - previousRewardPoints
            )
        }
    }

    private static func relatedWantBonus(
        for definition: WantFearDefinition,
        slot: WantFearSlot,
        in state: AspirationState,
        catalog: WantFearCatalog
    ) throws -> Int {
        guard case let .gameEvent(wantEventID) = definition.trigger,
              let selection = state.lifetimeWant
        else {
            return 0
        }
        guard let lifetimeWant = catalog.lifetimeWantDefinition(for: selection.definitionID) else {
            throw LifetimeWantError.missingDefinition(selection.definitionID)
        }
        guard lifetimeWant.eventID == wantEventID,
              selection.target == nil || selection.target == slot.target
        else {
            return 0
        }
        return definition.rewardPoints / 2
    }

    // MARK: - Rolling

    /// Draws one eligible definition not already on the board.
    ///
    /// Candidates are visited in ID order so a seed always gives the same result.
    private static func roll(
        _ kind: WantFearKind,
        excluding board: [WantFearSlot],
        in state: inout AspirationState,
        catalog: WantFearCatalog,
        motives: MotiveLevels
    ) -> WantFearID? {
        let shown = Set(board.map(\.definitionID))
        let candidates = catalog.definitions.compactMap { definition -> (WantFearID, Double)? in
            guard definition.kind == kind, !shown.contains(definition.id) else {
                return nil
            }
            let weight = definition.rollWeight(tags: state.profile.tags, motives: motives)
            return weight > 0 ? (definition.id, weight) : nil
        }
        let totalWeight = candidates.reduce(0) { $0 + $1.1 }
        guard totalWeight > 0, totalWeight.isFinite else {
            return nil
        }

        var remaining = state.nextUnitInterval() * totalWeight
        for (id, weight) in candidates {
            remaining -= weight
            if remaining < 0 {
                return id
            }
        }
        return candidates.last?.0
    }

    private static func setLock(
        _ isLocked: Bool,
        on id: WantFearID,
        in state: AspirationState
    ) throws -> AspirationState {
        var next = state
        for kind in [WantFearKind.want, .fear] {
            var slots = state.slots(for: kind)
            guard let index = slots.firstIndex(where: { $0.definitionID == id }) else {
                continue
            }
            guard slots[index].isLocked != isLocked else {
                return state
            }
            if isLocked {
                let lockedCount = (state.wants + state.fears).count(where: \.isLocked)
                guard lockedCount < state.profile.lockLimit else {
                    throw AspirationError.lockLimitReached
                }
            }
            slots[index] = WantFearSlot(
                definitionID: id,
                isLocked: isLocked,
                ageSeconds: slots[index].ageSeconds,
                target: slots[index].target
            )
            next.setSlots(slots, for: kind)
            return next
        }
        throw AspirationError.notOnBoard(id)
    }

    private static func definition(
        for slot: WantFearSlot,
        of kind: WantFearKind,
        in catalog: WantFearCatalog,
        validatingTarget: Bool = true
    ) throws -> WantFearDefinition {
        guard let definition = catalog.definition(for: slot.definitionID) else {
            throw AspirationError.missingDefinition(slot.definitionID)
        }
        guard definition.kind == kind else {
            throw AspirationError.kindMismatch(slot.definitionID)
        }
        if validatingTarget,
           let target = slot.target,
           !supportsTarget(target, for: definition.trigger)
        {
            throw WantFearTargetError.incompatibleTarget(
                wantFearID: slot.definitionID,
                target: target
            )
        }
        return definition
    }

    private static func supportsTarget(_ target: WantFearTarget, for trigger: WantFearTrigger) -> Bool {
        switch trigger {
        case .gameEvent:
            return true
        case .interactionCompleted:
            if case .item = target {
                return true
            }
            return false
        case .motiveBelow:
            return false
        }
    }

    private static func clampedAspiration(_ value: Double) -> Double {
        min(max(value, AspirationState.minimumAspiration), AspirationState.maximumAspiration)
    }
}
