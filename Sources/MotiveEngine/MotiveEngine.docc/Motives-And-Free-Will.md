# Motives and Free Will

See how needs turn into decisions, and how to tune them.

## Overview

Every Sim has six motives, from ``MotiveType/hunger`` to ``MotiveType/fun``. Each
one runs from 0 to 100, and lower means more urgent. Motives fall over time, and
interactions and buffs raise them.

``MotiveLevels`` always holds all six. ``MotiveSystem`` takes levels and returns
new ones, so you can use it without a session:

@Snippet(path: "freeWill", slice: "motives")

Rates are in points per simulated second. A negative ``MotiveSignal`` drains a
motive, which is how a workout can cost energy.

### How a Sim decides

An idle Sim considers every interaction on its lot that it can reach and start.
``AutonomyScoringSystem`` scores each one by asking how much it promises and how
badly the Sim needs it:

- **Urgency** is `(100 - level) / 100`. A motive at 20 has an urgency of 0.8, and
  a full one has none.
- **Score** is the sum, over all motives, of the advertised rate times urgency.

@Snippet(path: "freeWill", slice: "rank")

With hunger at 20 and fun at 50, the fridge scores 2 × 0.8 = 1.6 and beats the
television at 3 × 0.5 = 1.5, even though the television promises more.

The highest score above zero wins. If nothing scores above zero, the Sim stays
idle. Equal scores go to the item instance whose ID sorts first, then the
definition ID, then the interaction ID.

### Tune the behavior

- **Advertise more or less than you deliver.** ``MotiveBenefit`` values drive the
  choice, and ``MotiveSignal`` values do the work. A disappointing but tempting
  fridge is two different numbers.
- **Advertise a cost.** A negative benefit lowers the score, most of all when that
  motive is already low.
- **Compare rates, not totals.** Duration isn't part of the score. A short
  interaction and a long one with the same rate look equally good.
- **Distance isn't part of the score either.** A Sim will cross the lot for a
  slightly better fridge.

The contributions on each ``ScoredInteractionOffer`` show where a score came
from, which helps when a Sim does something surprising.

### Who gets to choose

Free will acts only for a Sim that has no action, isn't the target of another
Sim's action, and wasn't just told to cancel. It never interrupts a running
action, however urgent another need becomes. If your game wants that, watch the
motives and send ``SimulationCommand/cancelInteraction(simID:)``.

There is no switch for turning free will off for one Sim yet.

### Use the systems separately

A session does all of this for you. The parts are also public, so you can build a
tool that previews decisions, for example. ``InteractionEligibilitySystem``
checks whether an offer can start, ``AutonomyScoringSystem`` ranks offers, and
``InteractionActionSystem`` runs them. Scoring doesn't check eligibility, so do
that first.
