/// A deterministic, read-only view of a validated simulation state.
public struct SimulationSnapshot: Equatable, Sendable {
    /// Sims ordered by stable identifier.
    public let sims: [SimStateData]

    /// Households ordered by stable identifier.
    public let households: [HouseholdState]

    /// Lots ordered by stable identifier.
    public let lots: [LotState]

    /// Directed relationship values ordered by source and target Sim ID.
    public let relationships: [SimRelationship]

    /// Creates a snapshot with top-level entities ordered by stable identifier.
    ///
    /// Construction is O(n log n) in the number of Sims, households, and lots.
    public init(state: SimulationState) {
        sims = state.sims.values.sorted { $0.id.rawValue < $1.id.rawValue }
        households = state.households.values.sorted { $0.id.rawValue < $1.id.rawValue }
        lots = state.lots.values.sorted { $0.id.rawValue < $1.id.rawValue }
        relationships = state.relationships
    }
}

/// A typed fact about a change produced during a simulation step.
public enum SimulationEvent: Equatable, Sendable {
    /// A Sim's motive values changed.
    case motivesChanged(simID: SimID, motives: MotiveLevels)

    /// Buff rules and timed buffs contributed effects to a Sim.
    case buffsApplied(simID: SimID, effects: [BuffEffect])

    /// A timed buff started or restarted on a Sim.
    case timedBuffApplied(simID: SimID, buff: TimedBuff)

    /// A timed buff ran out.
    case timedBuffExpired(simID: SimID, buffID: BuffID)

    /// A Sim's interaction action state changed.
    case actionChanged(simID: SimID, action: InteractionActionState)

    /// A Sim's current lot changed.
    ///
    /// Sessions don't move Sims between lots yet, so no step reports this.
    case currentLotChanged(simID: SimID, from: LotID?, to: LotID?)

    /// A directed relationship value changed.
    case relationshipChanged(from: SimID, to: SimID, previous: Double?, current: Double)

    /// A Sim changed grid position on its current lot.
    case positionChanged(simID: SimID, from: GridPosition, to: GridPosition)

    /// An interaction's script failed and free will skips it for a while.
    case interactionCoolingDown(InteractionReference, failureCount: Int, seconds: Double)

    /// An interaction's script kept failing and is disabled. The interaction
    /// now uses its written effects.
    case scriptDisabled(InteractionReference)

    /// An interaction's script kept failing and it has no written effects to
    /// fall back on, so the interaction is disabled.
    case interactionDisabled(InteractionReference)

    /// A content pack was disabled. Its items offer nothing until re-enabled.
    case packDisabled(ContentPackID, reason: PackDisableReason)

    /// A disabled interaction or script was re-enabled.
    case interactionEnabled(InteractionReference)

    /// A disabled pack was re-enabled.
    case packEnabled(ContentPackID)
}

/// The resulting snapshot and ordered events from one simulation step.
public struct SimulationStepResult: Equatable, Sendable {
    /// The simulation state after the step.
    public let snapshot: SimulationSnapshot

    /// Facts produced during the step, in emission order.
    public let events: [SimulationEvent]

    /// Creates a result for one completed simulation step.
    public init(snapshot: SimulationSnapshot, events: [SimulationEvent] = []) {
        self.snapshot = snapshot
        self.events = events
    }
}
