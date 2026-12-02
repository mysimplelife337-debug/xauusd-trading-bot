# GoldBot safety and strategy notes

## Signal model

Signals are evaluated once per new bar using closed bars only:

- **Long:** fast EMA is above slow EMA, latest closed price is above the fast EMA, and RSI(14) crosses back above 45 after being below it.
- **Short:** fast EMA is below slow EMA, latest closed price is below the fast EMA, and RSI crosses back below 55 after being above it.
- Stop distance is ATR(14) × configured multiplier; take-profit is stop distance × reward/risk input.

These rules are deliberately simple and auditable. They are not validated as profitable and do not implement or claim to implement institutional/SMC concepts. No strategy can guarantee returns.

## Controls

- Risk sizing uses equity, broker tick-size/value and volume constraints. Volume is rounded down. If the broker minimum volume would exceed the requested risk, the trade is skipped.
- Daily lock checks account-wide equity drawdown relative to an inferred broker-server-day opening balance. It blocks **new entries**; it does not close positions.
- One position per EA magic number and symbol. To trade multiple gold quote-currency streams, run one instance per symbol chart; each instance applies its risk percentage independently, so simultaneous positions can stack total exposure.
- The default empty `InpSymbol` uses the chart symbol. Symbol names must contain `XAU` or `GOLD`; broker suffixes/prefixes must match exactly.
- Spread ceiling is expressed in broker points, so calibrate it using the target symbol's point size and live/demo spread.
- Session inputs use broker server time, not UTC or local time. Equal start/end means the time filter is disabled.
- Demo accounts and Strategy Tester are permitted. Real accounts are denied unless `InpAllowLiveTrading=true` and `InpLiveConfirmation` exactly matches `I UNDERSTAND THE RISK`.

The daily-loss calculation depends on broker deal history availability and account-wide trades. Verify its behavior with the target broker before relying on it; it is not a guaranteed account-level risk circuit breaker.

## Deployment recommendation

1. Compile with the broker's current MT5/MetaEditor build.
2. Run Strategy Tester with real ticks if available, realistic commission, spread and slippage assumptions, and out-of-sample periods.
3. Forward-test on a demo account, including restarts and server-day rollover.
4. Review Journal/Experts output, order sizes, stop distances, and daily lock behavior.
5. Keep live execution disabled unless you independently understand and accept the risks.
