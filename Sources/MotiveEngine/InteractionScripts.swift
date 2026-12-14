/// A compiled Robusta script that computes motive effects for an interaction.
///
/// The script is parsed and validated once when created. It reads declared
/// inputs and reports effects by calling `effect.fulfill(motive, strength)`.
/// It cannot read or change simulation state directly.
public struct InteractionScript: Equatable, Sendable {
    /// The module name reserved for host-provided effect functions.
    static let effectModuleName = "effect"
    static let fulfillFunctionName = "effect.fulfill"

    let instructions: [Instruction]

    /// Parses and validates a Robusta program for interaction evaluation.
    ///
    /// Calls to `effect.fulfill` are checked where their arguments are
    /// literals: a wrong argument count, a literal of the wrong type, an
    /// unknown motive name, or a non-finite strength is rejected here rather
    /// than when a Sim first uses the interaction. Arguments computed at run
    /// time are still checked by `InteractionScriptSystem.evaluate`.
    ///
    /// - Throws: Lexer, parser, or ``ProgramError`` values for invalid source,
    ///   or ``InteractionScriptError`` for a reserved `effect` module or an
    ///   invalid literal `effect.fulfill` call.
    public init(source: String, using frontend: any Frontend = RobustaFrontend()) throws {
        let instructions = try RobustaCompiler.validatedInstructions(source, using: frontend)
        for instruction in instructions {
            if case .module(let name, _) = instruction, name == Self.effectModuleName {
                throw InteractionScriptError.reservedModule(name)
            }
        }
        try Self.validateEffectCalls(in: instructions)
        self.instructions = instructions
    }

    /// Checks every `effect.fulfill` call, including those in nested blocks.
    private static func validateEffectCalls(in instructions: [Instruction]) throws {
        for (index, instruction) in instructions.enumerated() {
            for block in nestedBlocks(of: instruction) {
                try validateEffectCalls(in: block)
            }
            guard case .call(let name, let argumentCount) = instruction, name == fulfillFunctionName
            else {
                continue
            }
            guard argumentCount == 2 else {
                throw InteractionScriptError.invalidEffectArguments
            }
            try validateLiteralArguments(endingBefore: index, in: instructions)
        }
    }

    /// Checks arguments that are single literal instructions.
    ///
    /// Every expression ends with its final operation, so a literal push is
    /// a whole argument only when it is the last instruction of that argument.
    /// The motive argument can be located only when the strength is a literal.
    private static func validateLiteralArguments(
        endingBefore callIndex: Int,
        in instructions: [Instruction]
    ) throws {
        guard callIndex >= 1, let strength = literal(instructions[callIndex - 1]) else {
            return
        }
        guard callIndex >= 2, let motive = literal(instructions[callIndex - 2]) else {
            return
        }
        guard case .string(let motiveName) = motive, case .number(let value) = strength else {
            throw InteractionScriptError.invalidEffectArguments
        }
        guard let motiveType = MotiveType(rawValue: motiveName) else {
            throw InteractionScriptError.unknownMotive(motiveName)
        }
        guard value.isFinite else {
            throw InteractionScriptError.nonFiniteEffect(motiveType)
        }
    }

    private static func literal(_ instruction: Instruction) -> HostValue? {
        switch instruction {
        case .pushNumber(let value): .number(value)
        case .pushBoolean(let value): .boolean(value)
        case .pushTrilean(let value): .trilean(value)
        case .pushString(let value): .string(value)
        case .pushNone: HostValue.none
        default: nil
        }
    }

    private static func nestedBlocks(of instruction: Instruction) -> [[Instruction]] {
        switch instruction {
        case .conditional(let condition, let then, let otherwise):
            [condition, then, otherwise]
        case .loop(let condition, let body):
            [condition, body]
        case .match(let expression, let cases):
            [expression] + cases.map(\.1)
        case .attempt(let body, _, let handler):
            [body, handler]
        case .function(_, _, let body), .module(_, let body), .stateDeclaration(_, let body):
            [body]
        default:
            []
        }
    }
}

/// Why an interaction script could not provide effects.
public enum InteractionScriptFailure: Error, Equatable, Sendable {
    /// The script threw, failed at run time, or hit the instruction limit.
    case runtime(RuntimeError)

    /// The script reported an effect the engine rejected.
    case invalidEffect(InteractionScriptError)
}

/// The read-only values an interaction script can read.
///
/// Scripts read these as dotted names:
///
/// - `sim.id` and `sim.posture` (`"standing"` or `"sitting"`) are strings.
/// - `sim.hunger`, `sim.energy`, `sim.hygiene`, `sim.bladder`, `sim.social`,
///   and `sim.fun` are the Sim's motive levels.
/// - `item.id` and `item.definition` are the offer's instance and definition IDs.
/// - `interaction.id` and `interaction.name` are strings, and
///   `interaction.duration` is the duration in seconds.
/// - `target.id`, `target.posture`, and `target.<motive>` are available for
///   Sim-targeted interactions.
public struct InteractionScriptInput: Sendable {
    /// The Sim the interaction is evaluated for.
    public let sim: SimStateData

    /// The interaction candidate being evaluated.
    public let offer: InteractionOffer

    /// The target Sim for a Sim-targeted interaction, if present.
    public let targetSim: SimStateData?

    /// Creates script input for one Sim and offer.
    public init(sim: SimStateData, offer: InteractionOffer, targetSim: SimStateData? = nil) {
        self.sim = sim
        self.offer = offer
        self.targetSim = targetSim
    }

    var hostValues: [String: HostValue] {
        var values: [String: HostValue] = [
            "sim.id": .string(sim.id.rawValue),
            "sim.posture": .string(sim.posture.rawValue),
            "item.id": .string(offer.itemInstanceID.rawValue),
            "item.definition": .string(offer.itemDefinitionID.rawValue),
            "interaction.id": .string(offer.interactionDefinitionID.rawValue),
            "interaction.name": .string(offer.name),
            "interaction.duration": .number(offer.durationSeconds),
        ]
        for motiveType in MotiveType.allCases {
            values["sim.\(motiveType.rawValue)"] = .number(sim.motives.level(for: motiveType))
        }
        if let targetSim {
            values["target.id"] = .string(targetSim.id.rawValue)
            values["target.posture"] = .string(targetSim.posture.rawValue)
            for motiveType in MotiveType.allCases {
                values["target.\(motiveType.rawValue)"] = .number(
                    targetSim.motives.level(for: motiveType)
                )
            }
        }
        return values
    }
}

/// The validated output of one interaction script run.
public struct InteractionScriptResult: Equatable, Sendable {
    /// Per-second motive effects in the order the script reported them.
    public let motiveEffects: [MotiveSignal]

    /// Lines written by `print`, for diagnostics.
    public let output: [String]
}

/// An invalid interaction script or script result.
public enum InteractionScriptError: Error, Equatable, Sendable {
    /// The script declares a module reserved for host functions.
    case reservedModule(String)

    /// `effect.fulfill` was not called with a string and a number.
    case invalidEffectArguments

    /// `effect.fulfill` named a motive the engine does not define.
    case unknownMotive(String)

    /// `effect.fulfill` reported a non-finite strength.
    case nonFiniteEffect(MotiveType)
}

/// Runs interaction scripts at the typed boundary between Robusta and the engine.
public enum InteractionScriptSystem {
    /// Runs a script against read-only input and validates its effects.
    ///
    /// The script cannot change simulation state. Its `effect.fulfill` calls
    /// are recorded and returned as motive signals; applying them is the
    /// caller's responsibility. The same script and input always produce the
    /// same result.
    ///
    /// - Throws: ``RuntimeError`` when the script fails, including the VM's
    ///   instruction limit, or ``InteractionScriptError`` for invalid effects.
    public static func evaluate(
        _ script: InteractionScript,
        input: InteractionScriptInput
    ) throws -> InteractionScriptResult {
        var interpreter = Interpreter(
            instructions: script.instructions,
            hostValues: input.hostValues,
            hostFunctions: [InteractionScript.fulfillFunctionName: 2]
        )
        let output = try interpreter.run()

        let effects = try interpreter.hostCalls.map { call in
            guard call.arguments.count == 2,
                case .string(let motiveName) = call.arguments[0],
                case .number(let strength) = call.arguments[1]
            else {
                throw InteractionScriptError.invalidEffectArguments
            }
            guard let motiveType = MotiveType(rawValue: motiveName) else {
                throw InteractionScriptError.unknownMotive(motiveName)
            }
            guard strength.isFinite else {
                throw InteractionScriptError.nonFiniteEffect(motiveType)
            }
            return MotiveSignal(motiveType: motiveType, strengthPerSecond: strength)
        }
        return InteractionScriptResult(motiveEffects: effects, output: output)
    }
}
