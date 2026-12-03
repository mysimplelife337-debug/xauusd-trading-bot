# VS Code and MetaTrader 5 setup (Windows)

## Prerequisites

- Windows 10/11
- MetaTrader 5 desktop installed by your broker (includes MetaEditor)
- Visual Studio Code
- This repository cloned locally

VS Code provides editing and task launch only. MQL5 compilation is performed by MetaEditor. This project uses no extra VS Code extension or external package requirement.

## Configure MetaEditor

The build script checks `MT5_METAEDITOR_PATH` and common MetaTrader installation locations. If it does not find MetaEditor, set the environment variable in the VS Code terminal:

```powershell
$env:MT5_METAEDITOR_PATH = 'C:\Program Files\YourBroker MT5\MetaEditor64.exe'
```

Find the actual location from your MT5 shortcut or installation folder. Keep the path private if it contains personal directory names; it is not committed to Git.

## Build in VS Code

Open the repository folder in VS Code. Select **Terminal → Run Task → Build GoldBot (MetaEditor)**. Alternatively:

```powershell
.\scripts\build.ps1
```

Specify a non-standard MetaEditor location directly:

```powershell
.\scripts\build.ps1 -MetaEditorPath 'C:\Program Files\Broker MT5\MetaEditor64.exe'
```

A successful compile creates `MQL5/Experts/GoldBot/GoldBot.ex5`. Read the build log printed by the script; compilation success must be confirmed locally. The `.ex5` output is ignored by Git.

## Install into an MT5 terminal

In MT5 choose **File → Open Data Folder**. The opened folder should contain an `MQL5` directory. Copy the source with:

```powershell
.\scripts\install.ps1 -DataPath 'C:\Users\<you>\AppData\Roaming\MetaQuotes\Terminal\<terminal-id>'
```

Or use VS Code task **Install GoldBot to MT5**; it prompts for the data-folder path if `MT5_DATA_PATH` is unset. You can set `MT5_DATA_PATH` in the terminal before running it. The script copies the `.mq5` source into `MQL5/Experts/GoldBot/`; MT5/MetaEditor can compile it there.

After installation, in MT5 refresh **Navigator → Expert Advisors**, or restart the terminal. Attach the EA to an H1 gold chart. `InpSymbol` is empty by default, so each instance uses its chart's symbol. For multiple gold quote-currency streams, open one H1 chart per symbol and attach a separate EA instance to each. Symbol names must contain `XAU` or `GOLD`; explicit broker suffixes/prefixes must match exactly.

Each instance applies its risk percentage independently. Simultaneous positions across charts can therefore stack total exposure, while the daily loss limit is account-wide. Keep the terminal open on the machine hosting the EA. The iPad client can monitor but does not execute EAs.

## Read-only status monitor

The EA writes status-only CSV files to MT5's shared `Common\Files` folder every five seconds. Run `scripts\open-monitor.cmd` to open the Windows monitor. It shows EA attachment/status, account mode, MT5 trade permissions, and positions for each GoldBot instance. It cannot enable Algo Trading, submit orders, or manage positions. If no status appears, install and compile the updated EA, then reattach it to the chart. A "Ready" status only means the EA may evaluate signals; it does not mean a position is open.

## Strategy Tester

1. In MT5 press **Ctrl+R** to open Strategy Tester.
2. Choose GoldBot, exact broker symbol, H1, and a historical range with adequate data.
3. Use **Every tick based on real ticks** when broker history supports it.
4. Configure realistic commission, spread, swap, and deposit/account currency.
5. Review the report and Journal, then repeat on an untouched out-of-sample period.
6. Forward-test on demo before considering any live deployment.

Backtests can be misleading due to overfitting, historical data quality, symbol contract differences, and execution assumptions.

## Troubleshooting

- **MetaEditor not found:** set `MT5_METAEDITOR_PATH` or pass `-MetaEditorPath`.
- **Symbol unavailable:** enable the broker's exact gold instrument in Market Watch and set `InpSymbol` accordingly. Empty input uses the chart symbol.
- **No trades:** check H1 history, algo-trading permissions, server-time session, spread limit, demo/tester mode, and Experts/Journal logs. No trades may also simply mean no signal.
- **EA appears in source but not list:** compile in MetaEditor and refresh Navigator.
- **iPad:** install/run on Windows MT5 or a VPS; mobile MT5 does not host Expert Advisors.
