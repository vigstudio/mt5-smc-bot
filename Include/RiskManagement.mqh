//+------------------------------------------------------------------+
//| RiskManagement.mqh - Risk Management Module                           |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      ""
#property version   "1.00"
#property strict

#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| Risk Management Input Parameters                                     |
//+------------------------------------------------------------------+
input double RISK_PER_TRADE = 2.0;              // % of balance per trade (Aggressive)
input double REWARD_RATIO = 2.0;                   // Risk:Reward ratio (2:1)
input int MAX_POSITIONS = 3;                         // Max concurrent positions
input double DAILY_LOSS_LIMIT = 10.0;              // Daily loss limit % (Aggressive)
input int MAX_SPREAD = 30;                          // Max spread (points)

//+------------------------------------------------------------------+
//| Daily Tracking Variables                                          |
//+------------------------------------------------------------------+
double g_dailyStartBalance = 0;
datetime g_dailyStartTime = 0;
double g_dailyPnL = 0.0;

//+------------------------------------------------------------------+
//| Position Sizing                                                |
//+------------------------------------------------------------------+

// Calculate Position Size Based on Risk
double calculatePositionSize(double entryPrice, double stopLoss, double accountRiskPercent = RISK_PER_TRADE) {
    // Get account balance
    double balance = AccountInfoDouble(ACCOUNT_BALANCE);
    if(balance <= 0) {
        logError("Invalid balance for position sizing");
        return 0;
    }

    // Calculate risk amount
    double riskAmount = balance * (accountRiskPercent / 100.0);

    // Calculate stop distance in price units
    double stopDistance = MathAbs(entryPrice - stopLoss);
    if(stopDistance <= 0) {
        logError("Invalid stop distance for position sizing");
        return 0;
    }

    // Get tick value
    double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    if(tickValue <= 0) {
        logError("Invalid tick value");
        return 0;
    }

    // Calculate position size in lots
    double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
    double pricePerLot = stopDistance / tickSize * tickValue;

    double positionSize = riskAmount / pricePerLot;

    // Normalize to lot step
    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    positionSize = MathFloor(positionSize / lotStep) * lotStep;

    // Check min/max lots
    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

    positionSize = MathMax(minLot, MathMin(maxLot, positionSize));

    // Normalize to 2 decimals
    positionSize = NormalizeDouble(positionSize, 2);

    logInfo("Position Size Calculation:");
    logInfo("  Balance: " + DoubleToString(balance, 2));
    logInfo("  Risk Amount: " + DoubleToString(riskAmount, 2));
    logInfo("  Stop Distance: " + DoubleToString(stopDistance / getPipValue(), 1) + " pips");
    logInfo("  Lot Size: " + DoubleToString(positionSize, 2));

    return positionSize;
}

//+------------------------------------------------------------------+
//| Stop Loss / Take Profit Calculation                                 |
//+------------------------------------------------------------------+

// Calculate Stop Loss Level
double calculateStopLoss(double entryPrice, ENUM_ORDER_TYPE orderType, int distancePips = 15) {
    double pipSize = getPipValue();

    if(orderType == ORDER_TYPE_BUY) {
        // Buy: SL below entry
        return entryPrice - (distancePips * pipSize);
    } else {
        // Sell: SL above entry
        return entryPrice + (distancePips * pipSize);
    }
}

// Calculate Take Profit Level
double calculateTakeProfit(double entryPrice, double stopLoss, double riskRewardRatio = REWARD_RATIO) {
    double riskDistance = MathAbs(entryPrice - stopLoss);
    double rewardDistance = riskDistance * riskRewardRatio;

    if(entryPrice > stopLoss) {
        // Buy: TP above entry
        return entryPrice + rewardDistance;
    } else {
        // Sell: TP below entry
        return entryPrice - rewardDistance;
    }
}

// Calculate SL Based on Order Block
double calculateStopFromOB(SMCOrderBlock &ob, ENUM_ORDER_TYPE orderType) {
    double pipSize = getPipValue();
    int slBuffer = 10;  // Buffer pips below/above OB

    if(orderType == ORDER_TYPE_BUY && ob.type == OB_BULLISH) {
        // Buy from Bullish OB - SL below OB low
        return ob.lowPrice - (slBuffer * pipSize);
    } else if(orderType == ORDER_TYPE_SELL && ob.type == OB_BEARISH) {
        // Sell from Bearish OB - SL above OB high
        return ob.highPrice + (slBuffer * pipSize);
    }

    // Fallback to default SL
    double currentPrice = SymbolInfoDouble(_Symbol, (orderType == ORDER_TYPE_BUY) ? SYMBOL_ASK : SYMBOL_BID);
    return calculateStopLoss(currentPrice, orderType, 15);
}

//+------------------------------------------------------------------+
//| Risk Validation                                                 |
//+------------------------------------------------------------------+

// Validate Risk Before Entry
bool validateRiskEntry() {
    // 1. Check spread
    long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
    if(spread > MAX_SPREAD) {
        logWarning("Spread too high: " + IntegerToString(spread) + " points (max: " + IntegerToString(MAX_SPREAD) + ")");
        return false;
    }

    // 2. Check margin
    double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
    double requiredMargin = calculateRequiredMargin(0.1);  // Check for min lot
    if(requiredMargin > freeMargin * 0.5) {
        logWarning("Low margin warning. Free: " + DoubleToString(freeMargin, 2));
        // Don't block trade, just warn
    }

    // 3. Check daily loss limit
    if(checkDailyLossLimit()) {
        logError("Daily loss limit reached: " + DoubleToString(DAILY_LOSS_LIMIT) + "%");
        return false;
    }

    // 4. Check trading allowed
    if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) {
        logError("Trading not allowed by terminal");
        return false;
    }

    logInfo("Risk validation passed");
    return true;
}

// Check Daily Loss Limit
bool checkDailyLossLimit() {
    // Reset daily tracking on new day
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    MqlDateTime dailyDt;
    TimeToStruct(g_dailyStartTime, dailyDt);

    if(dt.day != dailyDt.day || dt.mon != dailyDt.mon || dt.year != dailyDt.year) {
        // New trading day - reset tracking
        g_dailyStartTime = TimeCurrent();
        g_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
        g_dailyPnL = 0;
        logInfo("New trading day - reset daily tracking");
        return false;
    }

    // Calculate current PnL
    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    g_dailyPnL = currentBalance - g_dailyStartBalance;
    double dailyPnLPercent = (g_dailyPnL / g_dailyStartBalance) * 100.0;

    if(dailyPnLPercent <= -DAILY_LOSS_LIMIT) {
        logWarning("Daily loss: " + DoubleToString(dailyPnLPercent, 2) + "% (limit: " + DoubleToString(DAILY_LOSS_LIMIT) + "%)");
        return true;
    }

    return false;
}

// Calculate Required Margin
double calculateRequiredMargin(double lots) {
    double margin;
    if(!OrderCalcMargin(ORDER_TYPE_BUY, _Symbol, lots, SymbolInfoDouble(_Symbol, SYMBOL_ASK), margin)) {
        logError("Margin calculation failed");
        return 0;
    }
    return margin;
}

//+------------------------------------------------------------------+
//| Position Limits                                                 |
//+------------------------------------------------------------------+

// Check if Can Open New Position
bool canOpenNewPosition() {
    int currentPositionCount = 0;
    double currentRisk = 0;

    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                currentPositionCount++;
                // Calculate current risk
                double posSL = PositionGetDouble(POSITION_SL);
                double posOpen = PositionGetDouble(POSITION_PRICE_OPEN);
                double posVolume = PositionGetDouble(POSITION_VOLUME);
                double riskAmount = MathAbs(posOpen - posSL) / getPipValue() * posVolume;
                currentRisk += riskAmount;
            }
        }
    }

    // Check max positions
    if(currentPositionCount >= MAX_POSITIONS) {
        logWarning("Max positions reached: " + IntegerToString(MAX_POSITIONS));
        return false;
    }

    // Check total risk
    double maxRisk = AccountInfoDouble(ACCOUNT_BALANCE) * (RISK_PER_TRADE / 100.0) * MAX_POSITIONS;
    if(currentRisk >= maxRisk) {
        logWarning("Maximum risk exposure reached");
        return false;
    }

    return true;
}

//+------------------------------------------------------------------+
//| Partial Take Profit                                              |
//+------------------------------------------------------------------+

// Calculate Partial Close Lots
double calculatePartialLots(double totalLots, double closePercent) {
    return NormalizeDouble(totalLots * closePercent, 2);
}

// Check if Partial TP Should Trigger
bool shouldTriggerPartialTP(ulong ticket, double partialTPPips) {
    if(!PositionSelectByTicket(ticket)) return false;

    double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
    double currentPrice = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ?
        SymbolInfoDouble(_Symbol, SYMBOL_BID) :
        SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    double profitPips = (currentPrice - openPrice) / getPipValue();

    if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL) {
        profitPips = -profitPips;  // Flip for sell
    }

    return (profitPips >= partialTPPips);
}

//+------------------------------------------------------------------+
//| Logging Functions                                                 |
//+------------------------------------------------------------------+
void logRiskInfo(string message) {
    Print("[RISK] ", message);
}

void logRiskWarning(string message) {
    Print("[RISK WARNING] ", message);
}

void logRiskError(string message) {
    Print("[RISK ERROR] ", message);
}

//+------------------------------------------------------------------+
