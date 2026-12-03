# Gold MT5 EA — demo-first starter

A self-contained MetaTrader 5 Expert Advisor project with a VS Code workspace, a PowerShell build task that calls MetaEditor, and an installer for the MT5 data folder. It uses only standard MQL5/MT5 APIs; no external libraries or copied third-party source are required.

> **Risk warning:** Automated trading can lose money rapidly. This project is research software, not investment advice, and has no verified profitability. Start with Strategy Tester and a demo account. The EA blocks real-account trading by default; enabling a code input does not make live use safe.

## What’s included

- `MQL5/Experts/GoldBot/GoldBot.mq5` — original demo-first EA source
- `.vscode/` — VS Code build task and MQL5 file associations
- `scripts/build.ps1` — compile using the MetaEditor installed with MT5
- `scripts/install.ps1` — copy source into a selected MT5 terminal data folder
- `scripts/open-monitor.cmd` — open a local, read-only status window
- `docs/STRATEGY.md` — entry logic and safety behavior
- `docs/SETUP_VSCODE.md` — Windows, VS Code, and MT5 setup
- `docs/REFERENCES.md` — public GitHub research and license notes

There are no DLLs, API keys, external Python packages, indicators, or downloaded trading data to install. MT5 and MetaEditor are required to compile and run the Expert Advisor.

## Read-only monitor

After installing and compiling the updated EA, run `scripts/open-monitor.cmd` to see each attached GoldBot instance, its MT5/account permissions, and any open position managed by that instance. The EA writes status-only CSV files to MT5's shared `Common\Files` folder; the monitor only reads those files. It cannot enable Algo Trading, send orders, or manage positions. A "Ready" status means the EA may look for a strategy signal, not that it has an open trade.

## Strategy defaults

- Uses the attached chart's gold symbol by default; an exact broker symbol can be configured explicitly
- H1 chart / signal timeframe
- EMA 20/50 trend filter
- RSI(14) pullback recovery trigger
- ATR(14) stop distance × 2; take-profit 1.5R
- Risk-based sizing, default 0.25% equity per trade
- One position per EA instance and symbol; separate chart instances can hold simultaneous positions
- Daily account-equity drawdown entry lock, default 2%
- Spread ceiling, default 100 points; server-time session window
- New-bar signal evaluation
- Real-account execution disabled by default; exact opt-in phrase required too

Strategy choices are transparent starting points, not established edges. Broker contract sizes, tick values, point sizes, execution, spread, and symbol naming vary. See `docs/STRATEGY.md`.

## Quick start on Windows

1. Install MT5 for Windows from your broker and open a **demo** account. The iPad MT5 app can monitor the account, but cannot host an EA.
2. Install VS Code and open this repository folder.
3. In PowerShell, set the MetaEditor path if auto-discovery cannot find it:

   ```powershell
   $env:MT5_METAEDITOR_PATH = 'C:\Path\To\MetaEditor64.exe'
   ```

4. In VS Code, run **Terminal → Run Task → Build GoldBot (MetaEditor)**, or run:

   ```powershell
   .\scripts\build.ps1
   ```

5. Copy the source to the MT5 data directory with **Terminal → Run Task → Install GoldBot to MT5**, or run:

   ```powershell
   .\scripts\install.ps1 -DataPath 'C:\Users\you\AppData\Roaming\MetaQuotes\Terminal\<terminal-id>'
   ```

6. In MT5 select **File → Open Data Folder** to confirm the correct terminal folder. Open **Navigator → Expert Advisors**, refresh, and attach `GoldBot` to the broker’s exact gold-symbol H1 chart. For multiple gold symbols, attach one instance to each H1 chart.
7. Keep `InpAllowLiveTrading=false`. Backtest first, then forward-test on demo.

Full instructions and troubleshooting: [`docs/SETUP_VSCODE.md`](docs/SETUP_VSCODE.md).

## Symbol / quote currency

`InpSymbol` defaults to an empty string, which uses the attached chart's symbol. Attach one EA instance per H1 gold chart to handle multiple quote-currency streams. Symbol names must contain `XAU` or `GOLD`, and explicit broker suffixes/prefixes must match exactly. Each instance sizes risk per trade independently, so simultaneous positions can stack total exposure. The strategy is not validated across quote currencies or brokers.

## Build and tests

The VS Code task invokes the locally installed MetaEditor compiler; it does not download one. A successful build writes `.ex5` beside the `.mq5` source. The generated binary is ignored by Git. Strategy Tester instructions are in the setup guide. No compilation or broker-specific Strategy Tester run is claimed until performed locally.

## License

This project is distributed under the MIT License in [`LICENSE`](LICENSE). Third-party research links and their licenses are recorded in [`docs/REFERENCES.md`](docs/REFERENCES.md). This implementation is original and does not copy source from those projects.
