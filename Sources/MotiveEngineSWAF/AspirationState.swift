import MotiveEngine

/// Game-controlled settings for one Sim's wants and fears.
///
/// Replace a state's profile whenever the game changes these, for example
/// when a Sim gains a want slot or a new tag.
///
/// The defaults provide four wants, three fears, and one locked entry.
/// For wish-style behavior, use no fear slots, turn off aspiration tracking,
/// require promises, and set an offer lifetime. Locking an entry promises it,
/// and the lock limit is the number of entries that can be promised at once.
/// A fulfillment buff gives the Sim a temporary "Fulfilled" effect.
public struct AspirationProfile: Equatable, Sendable {
    /// Tags that shape which entries are rolled.
    public let tags: Set<SWAFTag>

    /// The number of want slots.
    public let wantSlots: Int

    /// The number of fear slots.
    public let fearSlots: Int

    /// The number of entries that can be locked at once.
    public let lockLimit: Int

    /// Whether fulfillment changes the aspiration bar.
    ///
    /// Reward points change either way. Turn this off for Sims, such as
    /// townies, whose bar should not move.
    public let tracksAspiration: Bool

    /// Whether realizing fears can lower the reward-point balance below zero.
    public let allowsNegativeRewardPoints: Bool

    /// Whether only locked (promised) entries can be fulfilled.
    public let requiresPromise: Bool

    /// How long an unlocked entry stays on the board, in simulated seconds.
    ///
    /// When set, `AspirationSystem.advance` removes unlocked entries that
    /// reach this age and leaves their slots empty until the next reroll.
    /// `nil` keeps entries until they are rerolled.
    public let offerLifetimeSeconds: Double?

    /// A timed buff granted each time a want is fulfilled, if any.
    ///
    /// Fulfilling another want while it is active restarts it.
    public let fulfillmentBuff: TimedBuff?

    /// Creates a profile. The defaults are four wants, three fears, and one
    /// lock, without promises or expiry.
    ///
    /// - Throws: `AspirationError.invalidProfile` for a negative count or an
    ///   offer lifetime that is not positive and finite.
    public init(
        tags: Set<SWAFTag> = [],
        wantSlots: Int = 4,
        fearSlots: Int = 3,
        lockLimit: Int = 1,
        tracksAspiration: Bool = true,
        allowsNegativeRewardPoints: Bool = false,
        requiresPromise: Bool = false,
        offerLifetimeSeconds: Double? = nil,
        fulfillmentBuff: TimedBuff? = nil
    ) throws {
        guard wantSlots >= 0, fearSlots >= 0, lockLimit >= 0 else {
            throw AspirationError.invalidProfile
        }
        if let offerLifetimeSeconds {
            guard offerLifetimeSeconds.isFinite, offerLifetimeSeconds > 0 else {
                throw AspirationError.invalidProfile
            }
        }
        self.tags = tags
        self.wantSlots = wantSlots
        self.fearSlots = fearSlots
        self.lockLimit = lockLimit
        self.tracksAspiration = tracksAspiration
        self.allowsNegativeRewardPoints = allowsNegativeRewardPoints
        self.requiresPromise = requiresPromise
        self.offerLifetimeSeconds = offerLifetimeSeconds
        self.fulfillmentBuff = fulfillmentBuff
    }
}

/// One want or fear currently shown to the player.
public struct WantFearSlot: Equatable, Sendable {
    /// The rolled definition.
    public let definitionID: WantFearID

    /// Whether the entry is exempt from rerolls and expiry until fulfilled.
    ///
    /// When the profile requires promises, a locked entry is promised.
    public let isLocked: Bool

    /// Simulated seconds since the entry was rolled.
    public let ageSeconds: Double

    /// The specific Sim or item this entry refers to, if any.
    public let target: WantFearTarget?

    /// Creates a board entry.
    public init(
        definitionID: WantFearID,
        isLocked: Bool = false,
        ageSeconds: Double = 0,
        target: WantFearTarget? = nil
    ) {
        self.definitionID = definitionID
        self.isLocked = isLocked
        self.ageSeconds = ageSeconds
        self.target = target
    }
}

/// One Sim's wants and fears, memory history, lifetime want, and aspiration.
///
/// A new Sim starts with an empty board; call `AspirationSystem.reroll` to
/// fill it. A saved board, memory history, and lifetime-want selection can be
/// restored by passing their values to the initializer.
public struct AspirationState: Equatable, Sendable {
    /// The lowest aspiration value.
    public static let minimumAspiration = MotiveLevels.minimumValue

    /// The highest aspiration value.
    public static let maximumAspiration = MotiveLevels.maximumValue

    /// The Sim this state belongs to.
    public let simID: SimID

    /// Game-controlled settings.
    ///
    /// Slot counts and tags take effect at the next roll. The other settings
    /// apply from the next operation.
    public var profile: AspirationProfile

    /// Current wants in slot order.
    public internal(set) var wants: [WantFearSlot]

    /// Current fears in slot order.
    public internal(set) var fears: [WantFearSlot]

    /// Notable game-reported facts, in the order they were recorded.
    public private(set) var memories: [SWAFMemory]

    /// The selected lifetime want, if the game has assigned one.
    public private(set) var lifetimeWant: LifetimeWantState?

    /// The aspiration bar, from 0 to 100.
    public internal(set) var aspiration: Double

    /// Reward points available to spend. May be negative when the profile
    /// allows fear losses to exceed the current balance.
    public internal(set) var rewardPoints: Int

    var randomState: UInt64
    private var memoryIDs: Set<MemoryID>

    /// Creates a state, optionally restoring its board, memories, and
    /// selected lifetime want.
    ///
    /// The seed makes every roll repeatable. Board entries are checked
    /// against the catalog when an operation uses them.
    ///
    /// - Parameters:
    ///   - simID: The Sim this state belongs to.
    ///   - profile: The game's want, fear, and aspiration settings.
    ///   - wants: Restored short-term wants, if any.
    ///   - fears: Restored short-term fears, if any.
    ///   - memories: Restored notable facts, if any.
    ///   - aspiration: The restored aspiration value.
    ///   - rewardPoints: The restored reward-point balance.
    ///   - seed: The deterministic seed for future rolls.
    ///   - lifetimeWant: The selected goal to restore, if any.
    /// - Throws: ``AspirationError`` if aspiration is non-finite or outside
    ///   `0...100`, reward points are negative when disallowed, an entry
    ///   appears twice, or an entry's age is negative or non-finite. Throws
    ///   ``SWAFMemoryError/duplicateID(_:)`` if a memory occurrence ID
    ///   appears more than once.
    public init(
        simID: SimID,
        profile: AspirationProfile,
        wants: [WantFearSlot] = [],
        fears: [WantFearSlot] = [],
        memories: [SWAFMemory] = [],
        aspiration: Double = 50,
        rewardPoints: Int = 0,
        seed: UInt64,
        lifetimeWant: LifetimeWantState? = nil
    ) throws {
        var seenIDs: Set<WantFearID> = []
        for slot in wants + fears {
            guard seenIDs.insert(slot.definitionID).inserted else {
                throw AspirationError.duplicateBoardEntry(slot.definitionID)
            }
            guard slot.ageSeconds.isFinite, slot.ageSeconds >= 0 else {
                throw AspirationError.invalidSlotAge(slot.definitionID)
            }
        }
        var memoryIDs: Set<MemoryID> = []
        for memory in memories {
            guard memoryIDs.insert(memory.id).inserted else {
                throw SWAFMemoryError.duplicateID(memory.id)
            }
        }
        guard aspiration.isFinite,
              (Self.minimumAspiration ... Self.maximumAspiration).contains(aspiration)
        else {
            throw AspirationError.invalidAspiration
        }
        guard profile.allowsNegativeRewardPoints || rewardPoints >= 0 else {
            throw AspirationError.invalidRewardPoints
        }
        self.simID = simID
        self.profile = profile
        self.wants = wants
        self.fears = fears
        self.memories = memories
        self.lifetimeWant = lifetimeWant
        self.aspiration = aspiration
        self.rewardPoints = rewardPoints
        randomState = seed
        self.memoryIDs = memoryIDs
    }

    /// The board for one kind, in slot order.
    public func slots(for kind: WantFearKind) -> [WantFearSlot] {
        kind == .want ? wants : fears
    }

    mutating func setSlots(_ slots: [WantFearSlot], for kind: WantFearKind) {
        switch kind {
        case .want: wants = slots
        case .fear: fears = slots
        }
    }

    func containsMemory(withID id: MemoryID) -> Bool {
        memoryIDs.contains(id)
    }

    mutating func appendMemory(_ memory: SWAFMemory) {
        memories.append(memory)
        memoryIDs.insert(memory.id)
    }

    mutating func setLifetimeWant(_ lifetimeWant: LifetimeWantState?) {
        self.lifetimeWant = lifetimeWant
    }

    /// Returns a uniform value in `0..<1` and advances the generator.
    mutating func nextUnitInterval() -> Double {
        // SplitMix64 keeps rolls deterministic for a given seed.
        randomState &+= 0x9E37_79B9_7F4A_7C15
        var value = randomState
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        value ^= value >> 31
        return Double(value >> 11) * 0x1.0p-53
    }
}

/// An invalid aspiration state or operation.
public enum AspirationError: Error, Equatable, Sendable {
    /// A slot count or lock limit is negative, or the offer lifetime is not
    /// positive and finite.
    case invalidProfile

    /// A restored entry's age is negative or non-finite.
    case invalidSlotAge(WantFearID)

    /// Aspiration is non-finite or outside `0...100`.
    case invalidAspiration

    /// Reward points are negative when the profile disallows fear losses below zero.
    case invalidRewardPoints

    /// A reward-point addition or subtraction would overflow.
    case rewardPointsOverflow

    /// A board entry refers to a definition missing from the catalog.
    case missingDefinition(WantFearID)

    /// An entry appears more than once on a board.
    case duplicateBoardEntry(WantFearID)

    /// A board entry is shown as a want but defined as a fear, or the reverse.
    case kindMismatch(WantFearID)

    /// The entry is not on the Sim's board.
    case notOnBoard(WantFearID)

    /// The Sim already has as many locked entries as its profile allows.
    case lockLimitReached

    /// A decay rate or elapsed time is negative or non-finite.
    case invalidDecay

    /// Elapsed time is negative or non-finite.
    case invalidElapsedTime
}
