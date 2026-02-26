from dataclasses import dataclass


@dataclass(slots=True)
class RuleConfig:
    threshold_minutes: int = 35
    cooldown_minutes: int = 20


@dataclass(slots=True)
class RuleState:
    distracting_minutes: int = 0
    in_cooldown: bool = False
    workout_done: bool = False


def should_intervene(config: RuleConfig, state: RuleState) -> bool:
    if state.workout_done:
        return False
    if state.in_cooldown:
        return False
    return state.distracting_minutes >= config.threshold_minutes
