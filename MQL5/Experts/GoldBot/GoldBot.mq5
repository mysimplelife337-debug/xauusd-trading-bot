//+------------------------------------------------------------------+
//| GoldBot.mq5                                                      |
//| Original, demo-first trend/pullback EA.                          |
//| Research starter; no profitability claim.                        |
//+------------------------------------------------------------------+
#property copyright "mysimplelife337-debug"
#property version   "1.00"
#property strict
#property description "Demo-first EMA trend / RSI pullback EA with ATR risk controls"

#include <Trade/Trade.mqh>

CTrade trade;

input string          InpSymbol                = ""; // Empty uses the chart's gold symbol
input ENUM_TIMEFRAMES InpTimeframe             = PERIOD_H1;
input int             InpFastEMA               = 20;
input int             InpSlowEMA               = 50;
input int             InpRSIPeriod             = 14;
input int             InpATRPeriod             = 14;
input double          InpRiskPercent           = 0.25; // Equity risk per trade
input double          InpATRStopMultiplier     = 2.0;
input double          InpRewardRisk             = 1.5;
input double          InpDailyLossLimitPercent = 2.0; // Account equity drawdown
input int             InpMaxSpreadPoints       = 100;
input int             InpSessionStartHour      = 7;   // Broker server time
input int             InpSessionEndHour        = 20;  // Exclusive; supports overnight range
input ulong           InpMagicNumber           = 337001;
input int             InpDeviationPoints       = 50;
input bool            InpAllowLiveTrading      = false;
input string          InpLiveConfirmation      = "";

string   trade_symbol;
string   monitor_filename;
int      fast_ema_handle = INVALID_HANDLE;
int      slow_ema_handle = INVALID_HANDLE;
int      rsi_handle      = INVALID_HANDLE;
int      atr_handle      = INVALID_HANDLE;
datetime last_bar_time   = 0;

const string LIVE_CONFIRMATION_PHRASE = "I UNDERSTAND THE RISK";

int OnInit()
{
   trade_symbol = InpSymbol;
   if(StringLen(trade_symbol) == 0)
      trade_symbol = _Symbol;

   if(!IsGoldSymbol(trade_symbol))
   {
      Print("GoldBot requires a gold symbol containing XAU or GOLD: ", trade_symbol);
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpFastEMA <= 0 || InpSlowEMA <= InpFastEMA ||
      InpRSIPeriod <= 0 || InpATRPeriod <= 0 ||
      InpRiskPercent <= 0.0 || InpRiskPercent > 1.0 ||
      InpATRStopMultiplier <= 0.0 || InpRewardRisk <= 0.0 ||
      InpDailyLossLimitPercent <= 0.0 || InpMaxSpreadPoints < 0 ||
      InpSessionStartHour < 0 || InpSessionStartHour > 23 ||
      InpSessionEndHour < 0 || InpSessionEndHour > 23)
   {
      Print("Invalid inputs. Risk must be >0 and <=1 percent; verify periods and limits.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(!SymbolSelect(trade_symbol, true))
   {
      Print("Cannot select symbol: ", trade_symbol,
            ". Check the broker's exact symbol name in Market Watch.");
      return INIT_FAILED;
   }

   fast_ema_handle = iMA(trade_symbol, InpTimeframe, InpFastEMA, 0, MODE_EMA, PRICE_CLOSE);
   slow_ema_handle = iMA(trade_symbol, InpTimeframe, InpSlowEMA, 0, MODE_EMA, PRICE_CLOSE);
   rsi_handle = iRSI(trade_symbol, InpTimeframe, InpRSIPeriod, PRICE_CLOSE);
   atr_handle = iATR(trade_symbol, InpTimeframe, InpATRPeriod);

   if(fast_ema_handle == INVALID_HANDLE || slow_ema_handle == INVALID_HANDLE ||
      rsi_handle == INVALID_HANDLE || atr_handle == INVALID_HANDLE)
   {
      Print("Failed to initialize one or more indicator handles. Error: ", GetLastError());
      return INIT_FAILED;
   }

   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpDeviationPoints);
   trade.SetTypeFillingBySymbol(trade_symbol);

   last_bar_time = iTime(trade_symbol, InpTimeframe, 0);
   monitor_filename = "GoldBotStatus_" + trade_symbol + "_" +
                      IntegerToString((long)InpMagicNumber) + ".csv";
   if(!EventSetTimer(5))
      Print("Cannot start monitor status timer. Error: ", GetLastError());
   else
      WriteMonitorStatus("RUNNING");

   Print("GoldBot initialized for ", trade_symbol, " / ", EnumToString(InpTimeframe),
         ". Real-account trading is disabled unless explicitly opted into.");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   WriteMonitorStatus("DETACHED");
   if(fast_ema_handle != INVALID_HANDLE) IndicatorRelease(fast_ema_handle);
   if(slow_ema_handle != INVALID_HANDLE) IndicatorRelease(slow_ema_handle);
   if(rsi_handle != INVALID_HANDLE) IndicatorRelease(rsi_handle);
   if(atr_handle != INVALID_HANDLE) IndicatorRelease(atr_handle);
}

void OnTimer()
{
   WriteMonitorStatus("RUNNING");
}

void WriteMonitorStatus(const string instance_state)
{
   if(StringLen(monitor_filename) == 0)
      return;

   if(FileIsExist(monitor_filename, FILE_COMMON) &&
      !FileDelete(monitor_filename, FILE_COMMON))
   {
      Print("Cannot refresh read-only monitor status. Error: ", GetLastError());
      return;
   }

   int file = FileOpen(monitor_filename,
                       FILE_WRITE | FILE_CSV | FILE_COMMON |
                       FILE_SHARE_READ | FILE_SHARE_WRITE,
                       ';');
   if(file == INVALID_HANDLE)
   {
      Print("Cannot write read-only monitor status. Error: ", GetLastError());
      return;
   }

   int position_count = 0;
   string position_type = "None";
   double position_volume = 0.0;
   double position_open_price = 0.0;
   double position_profit = 0.0;
   double position_swap = 0.0;
   for(int index = PositionsTotal() - 1; index >= 0; --index)
   {
      ulong ticket = PositionGetTicket(index);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != trade_symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      ++position_count;
      if(position_count == 1)
      {
         ENUM_POSITION_TYPE type =
            (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
         position_type = type == POSITION_TYPE_BUY ? "Buy" : "Sell";
         position_volume = PositionGetDouble(POSITION_VOLUME);
         position_open_price = PositionGetDouble(POSITION_PRICE_OPEN);
         position_profit = PositionGetDouble(POSITION_PROFIT);
         position_swap = PositionGetDouble(POSITION_SWAP);
      }
   }

   ENUM_ACCOUNT_TRADE_MODE account_mode =
      (ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE);
   string account_mode_name = "Unknown";
   if(account_mode == ACCOUNT_TRADE_MODE_DEMO)
      account_mode_name = "Demo";
   else if(account_mode == ACCOUNT_TRADE_MODE_REAL)
      account_mode_name = "Real";
   else if(account_mode == ACCOUNT_TRADE_MODE_CONTEST)
      account_mode_name = "Contest";

   FileWrite(file,
             "version", "updated_local", "instance_state", "symbol", "timeframe",
             "account_mode", "account_currency", "terminal_connected",
             "terminal_algo_allowed", "account_trading_allowed", "bot_mode_allowed",
             "position_count", "position_type", "position_volume",
             "position_open_price", "position_profit", "position_swap");
   FileWrite(file,
             "1", TimeToString(TimeLocal(), TIME_DATE | TIME_SECONDS),
             instance_state, trade_symbol, EnumToString(InpTimeframe),
             account_mode_name, AccountInfoString(ACCOUNT_CURRENCY),
             (long)TerminalInfoInteger(TERMINAL_CONNECTED),
             (long)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED),
             (long)AccountInfoInteger(ACCOUNT_TRADE_ALLOWED),
             (long)TradingModeAllowed(), position_count, position_type,
             DoubleToString(position_volume, 2),
             DoubleToString(position_open_price,
                            (int)SymbolInfoInteger(trade_symbol, SYMBOL_DIGITS)),
             DoubleToString(position_profit, 2),
             DoubleToString(position_swap, 2));
   FileClose(file);
}

bool IsGoldSymbol(const string symbol)
{
   string normalized_symbol = symbol;
   StringToUpper(normalized_symbol);
   return StringFind(normalized_symbol, "XAU") >= 0 ||
          StringFind(normalized_symbol, "GOLD") >= 0;
}

void OnTick()
{
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) || !TradingModeAllowed())
      return;

   if(DailyLossLimitReached())
      return; // Blocks new entries; does not force-close existing positions.

   if(!IsNewBar() || HasOpenPositionForThisEA())
      return;

   if(!IsWithinSession() || !SpreadIsAcceptable())
      return;

   double fast_1, slow_1, rsi_1, rsi_2, atr_1;
   if(!ReadIndicatorValue(fast_ema_handle, 1, fast_1) ||
      !ReadIndicatorValue(slow_ema_handle, 1, slow_1) ||
      !ReadIndicatorValue(rsi_handle, 1, rsi_1) ||
      !ReadIndicatorValue(rsi_handle, 2, rsi_2) ||
      !ReadIndicatorValue(atr_handle, 1, atr_1))
      return;

   double close_1 = iClose(trade_symbol, InpTimeframe, 1);
   if(close_1 <= 0.0 || atr_1 <= 0.0)
      return;

   bool bullish_trend = fast_1 > slow_1 && close_1 > fast_1;
   bool bearish_trend = fast_1 < slow_1 && close_1 < fast_1;
   bool bullish_pullback_recovery = rsi_2 < 45.0 && rsi_1 >= 45.0;
   bool bearish_pullback_recovery = rsi_2 > 55.0 && rsi_1 <= 55.0;

   double stop_distance = atr_1 * InpATRStopMultiplier;
   if(bullish_trend && bullish_pullback_recovery)
      OpenPosition(ORDER_TYPE_BUY, stop_distance);
   else if(bearish_trend && bearish_pullback_recovery)
      OpenPosition(ORDER_TYPE_SELL, stop_distance);
}

bool TradingModeAllowed()
{
   // Backtests and demo accounts are allowed. Live accounts need both explicit gates.
   if((bool)MQLInfoInteger(MQL_TESTER))
      return true;

   ENUM_ACCOUNT_TRADE_MODE mode = (ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE);
   if(mode == ACCOUNT_TRADE_MODE_DEMO)
      return true;

   if(mode == ACCOUNT_TRADE_MODE_REAL && InpAllowLiveTrading &&
      InpLiveConfirmation == LIVE_CONFIRMATION_PHRASE)
      return true;

   return false;
}

bool IsNewBar()
{
   datetime current_bar = iTime(trade_symbol, InpTimeframe, 0);
   if(current_bar <= 0 || current_bar == last_bar_time)
      return false;

   last_bar_time = current_bar;
   return true;
}

bool ReadIndicatorValue(const int handle, const int shift, double &value)
{
   double buffer[1];
   if(CopyBuffer(handle, 0, shift, 1, buffer) != 1)
      return false;
   value = buffer[0];
   return MathIsValidNumber(value);
}

bool IsWithinSession()
{
   MqlDateTime server_time;
   TimeToStruct(TimeTradeServer(), server_time);

   if(InpSessionStartHour == InpSessionEndHour)
      return true; // Equal start/end means no session restriction.
   if(InpSessionStartHour < InpSessionEndHour)
      return server_time.hour >= InpSessionStartHour && server_time.hour < InpSessionEndHour;
   return server_time.hour >= InpSessionStartHour || server_time.hour < InpSessionEndHour;
}

bool SpreadIsAcceptable()
{
   MqlTick tick;
   if(!SymbolInfoTick(trade_symbol, tick) || tick.ask <= tick.bid)
      return false;

   double point = SymbolInfoDouble(trade_symbol, SYMBOL_POINT);
   if(point <= 0.0)
      return false;

   double spread_points = (tick.ask - tick.bid) / point;
   return spread_points <= (double)InpMaxSpreadPoints;
}

bool HasOpenPositionForThisEA()
{
   for(int index = PositionsTotal() - 1; index >= 0; --index)
   {
      ulong ticket = PositionGetTicket(index);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == trade_symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         return true;
   }
   return false;
}

// Reconstruct today's opening balance from today's closed account-wide deal P/L,
// then compare it with current equity. Broker server midnight defines the day.
bool DailyLossLimitReached()
{
   MqlDateTime now_parts;
   TimeToStruct(TimeTradeServer(), now_parts);
   now_parts.hour = 0;
   now_parts.min = 0;
   now_parts.sec = 0;
   datetime day_start = StructToTime(now_parts);

   if(!HistorySelect(day_start, TimeTradeServer()))
      return false; // No history data: do not infer a loss; log for operator visibility.

   double closed_pnl_today = 0.0;
   int total_deals = HistoryDealsTotal();
   for(int index = 0; index < total_deals; ++index)
   {
      ulong deal = HistoryDealGetTicket(index);
      if(deal == 0)
         continue;
      closed_pnl_today += HistoryDealGetDouble(deal, DEAL_PROFIT);
      closed_pnl_today += HistoryDealGetDouble(deal, DEAL_SWAP);
      closed_pnl_today += HistoryDealGetDouble(deal, DEAL_COMMISSION);
      closed_pnl_today += HistoryDealGetDouble(deal, DEAL_FEE);
   }

   double current_balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double current_equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double inferred_start_balance = current_balance - closed_pnl_today;
   if(inferred_start_balance <= 0.0)
      return false;

   double drawdown_percent = (inferred_start_balance - current_equity) /
                             inferred_start_balance * 100.0;
   return drawdown_percent >= InpDailyLossLimitPercent;
}

double CalculateVolume(const double stop_distance)
{
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double risk_money = equity * InpRiskPercent / 100.0;
   double tick_value = SymbolInfoDouble(trade_symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double tick_size = SymbolInfoDouble(trade_symbol, SYMBOL_TRADE_TICK_SIZE);
   double min_volume = SymbolInfoDouble(trade_symbol, SYMBOL_VOLUME_MIN);
   double max_volume = SymbolInfoDouble(trade_symbol, SYMBOL_VOLUME_MAX);
   double volume_step = SymbolInfoDouble(trade_symbol, SYMBOL_VOLUME_STEP);

   if(equity <= 0.0 || stop_distance <= 0.0 || risk_money <= 0.0 ||
      tick_value <= 0.0 || tick_size <= 0.0 || min_volume <= 0.0 ||
      max_volume < min_volume || volume_step <= 0.0)
      return 0.0;

   double loss_per_lot = stop_distance / tick_size * tick_value;
   if(loss_per_lot <= 0.0)
      return 0.0;

   double raw_volume = risk_money / loss_per_lot;
   // Never round up to broker minimum: that could exceed the requested risk.
   if(raw_volume < min_volume)
   {
      Print("Trade skipped: minimum broker volume would exceed configured risk.");
      return 0.0;
   }

   double volume = MathMin(raw_volume, max_volume);
   volume = MathFloor(volume / volume_step) * volume_step;
   if(volume < min_volume)
      return 0.0;

   return NormalizeDouble(volume, VolumeDigits(volume_step));
}

int VolumeDigits(const double step)
{
   for(int digits = 0; digits <= 8; ++digits)
      if(MathAbs(step - NormalizeDouble(step, digits)) < 1e-10)
         return digits;
   return 8;
}

void OpenPosition(const ENUM_ORDER_TYPE order_type, const double stop_distance)
{
   MqlTick tick;
   if(!SymbolInfoTick(trade_symbol, tick))
      return;

   double point = SymbolInfoDouble(trade_symbol, SYMBOL_POINT);
   long stop_level_points = SymbolInfoInteger(trade_symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(point <= 0.0 || stop_distance < (double)stop_level_points * point)
   {
      Print("Trade skipped: ATR stop is smaller than the broker's minimum stop distance.");
      return;
   }

   double volume = CalculateVolume(stop_distance);
   if(volume <= 0.0)
      return;

   bool is_buy = order_type == ORDER_TYPE_BUY;
   double entry = is_buy ? tick.ask : tick.bid;
   double stop_loss = is_buy ? entry - stop_distance : entry + stop_distance;
   double take_profit = is_buy ? entry + stop_distance * InpRewardRisk
                               : entry - stop_distance * InpRewardRisk;
   int digits = (int)SymbolInfoInteger(trade_symbol, SYMBOL_DIGITS);
   stop_loss = NormalizeDouble(stop_loss, digits);
   take_profit = NormalizeDouble(take_profit, digits);

   bool sent = is_buy
      ? trade.Buy(volume, trade_symbol, 0.0, stop_loss, take_profit, "GoldBot H1 pullback")
      : trade.Sell(volume, trade_symbol, 0.0, stop_loss, take_profit, "GoldBot H1 pullback");

   if(!sent || (trade.ResultRetcode() != TRADE_RETCODE_DONE &&
                trade.ResultRetcode() != TRADE_RETCODE_PLACED))
      Print("Order request did not complete: ", trade.ResultRetcode(), " ",
            trade.ResultRetcodeDescription());
   else
      Print("Order accepted. Verify fill, volume, SL and TP in the terminal.");
}
//+------------------------------------------------------------------+
