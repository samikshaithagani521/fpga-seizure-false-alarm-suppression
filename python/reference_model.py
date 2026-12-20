"""Window-level behavioural model of the false-alarm suppression stage.

It follows the Verilog one EEG window at a time:
  persistence_filter    : 3-of-5 positives (current window + last 4)
  cross_validation_gate : classifier AND persistence AND ssi_scaled >= threshold
  alarm_decision_fsm    : IDLE -> CANDIDATE -> CONFIRMED_ALARM -> COOLDOWN -> IDLE
The alarm is high for exactly one window per confirmed event, which is the
window index printed by tb_system.v ("ALARM at window i").
"""
IDLE, CANDIDATE, CONFIRMED, COOLDOWN = 0, 1, 2, 3


def run(preds, ssi_scaled, M=5, N=3, threshold=2000, cooldown_windows=10):
    history = [0] * (M - 1)            # last M-1 classifier outputs, newest last
    state, count = IDLE, 0
    persist, gate, alarm = [], [], []

    for p, s in zip(preds, ssi_scaled):
        p = int(p)
        pers = (p + sum(history)) >= N
        history = history[1:] + [p]
        g = bool(p and pers and s >= threshold)

        # FSM moves once per valid window, using this window's gate result
        if state == IDLE:
            count = 0
            if g:
                state = CANDIDATE
        elif state == CANDIDATE:
            state = CONFIRMED if g else IDLE
        elif state == CONFIRMED:
            state, count = COOLDOWN, 0
        elif state == COOLDOWN:
            if count >= cooldown_windows - 1:
                state, count = IDLE, 0
            else:
                count += 1

        persist.append(int(pers))
        gate.append(int(g))
        alarm.append(int(state == CONFIRMED))
    return persist, gate, alarm


def rising_edges(sig):
    prev, out = 0, []
    for i, v in enumerate(sig):
        if v and not prev:
            out.append(i)
        prev = v
    return out
