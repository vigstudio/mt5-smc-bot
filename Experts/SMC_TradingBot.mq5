//+------------------------------------------------------------------+
//|                                            SMC_TradingBot.mq5 |
//|                        Dark Magic Bot - SMC Trading EA     |
//|                                                                   |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      ""
#property version   "1.00"
#property strict

#include <Trade/Trade.mqh>
#include <../Include/SMCDefinitions.mqh>
#include <../Include/SMCUtils.mqh>
#include <../Include/RiskManagement.mqh>

//+------------------------------------------------------------------+
//| Input Parameters - Risk Management (Validated: Aggressive 2%)        |
//+------------------------------------------------------------------+
input group "=== Risk Management ==="
input double RISK_PER_TRADE = 2.0;              // % of balance per trade (Aggressive)
input double REWARD_RATIO = 2.0;                   // Risk:Reward ratio (2:1)
input int MAX_POSITIONS = 3;                         // Max concurrent positions
input double DAILY_LOSS_LIMIT = 10.0;              // Daily loss limit % (Aggressive)
input int MAX_SPREAD = 30;                          // Max spread (points)

// Entry Settings
input group "=== Entry Settings ==="
input int MIN_CONFIRMATIONS = 2;                     // Min confirmations required (Balanced)
input bool REQUIRE_FVG = true;                       // Require FVG alignment
input bool REQUIRE_BOS = true;                       // Require BOS confirmation
input bool REQUIRE_HTF = false;                      // Require HTF alignment

// Stop Loss Settings
input group "=== Stop Loss Settings ==="
input int STOP_DISTANCE_PIPS = 15;                   // Base SL distance (scalping)
input int TRAIL_DISTANCE_PIPS = 10;                  // Trailing stop distance
input int TRAIL_START_PIPS = 15;                    // When to start trailing
input bool USE_HYBRID_SL = true;                    // Hybrid: Fixed + Trailing

// Partial TP
input group "=== Partial Take Profit ==="
input bool ENABLE_PARTIAL_TP = true;                  // Enable partial close
input double PARTIAL_TP_PERCENT = 0.5;               // % to close at partial TP
input int PARTIAL_TP_PIPS = 15;                     // Partial TP distance

// News Filter
input group "=== News Filter ==="
input bool ENABLE_NEWS_FILTER = true;                  // Enable FF calendar filter
input int NEWS_IMPACT_FILTER = 2;                    // Min impact to filter (1-3)

//+------------------------------------------------------------------+
//| Global Variables                                                   |
//+------------------------------------------------------------------+
CTrade g_trade;
datetime g_lastTradeTime = 0;

// Signal tracking
SMCOrderBlock g_lastBuyOB;
SMCOrderBlock g_lastSellOB;
bool g_buyOBActive = false;
bool g_sellOBActive = false;

//+------------------------------------------------------------------+
//| Expert initialization function                                      |
//+------------------------------------------------------------------+
int OnInit() {
    logInfo("Initializing SMC Trading Bot v" + PROJECT_VERSION);

    // Initialize trade object
    g_trade.SetExpertMagicNumber(EA_MAGIC);
    g_trade.SetDeviationInPoints(10);
    g_trade.SetTypeFilling(ORDER_FILLING_IOC);

    // Initialize daily tracking
    g_dailyStartTime = TimeCurrent();
    g_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);

    // Initialize SMC arrays
    initializeSMCArrays();

    logInfo("EA initialized successfully");
    logInfo("Risk Profile: Aggressive (2% per trade)");
    logInfo("Timeframe: 15m scalping with 1H MTF");

    return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                    |
//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
    logInfo("EA deinitialized. Reason: " + IntegerToString(reason));

    // Clean up
    clearSMCArrays();
}

//+------------------------------------------------------------------+
//| Expert tick function                                               |
//+------------------------------------------------------------------+
void OnTick() {
    // Always update trailing stops
    if(USE_HYBRID_SL) {
        updateAllTrailingStops();
    }

    // Check partial TP for open positions
    if(ENABLE_PARTIAL_TP) {
        checkPartialTP();
    }

    // Only process new signals on new bar
    if(!isNewBar()) {
        return;
    }

    // Update SMC data (swings, OBs, FVGs)
    updateSMCData();

    // Check daily loss limit
    if(checkDailyLossLimit()) {
        logWarning("Daily loss limit reached. Stopping trading.");
        return;
    }

    // Check max positions
    if(!canOpenNewPosition()) {
        return;
    }

    // Check for entry signals
    int buySignal = checkBuySignal();
    int sellSignal = checkSellSignal();

    if(buySignal >= 100) {
        executeBuyTrade();
    } else if(sellSignal >= 100) {
        executeSellTrade();
    }
}

//+------------------------------------------------------------------+
//| Update SMC Data                                                   |
//+------------------------------------------------------------------+
void updateSMCData() {
    // Update swing points
    updateSwingPoints(200);

    // Update Order Blocks
    updateOrderBlocks();

    // Update FVGs
    updateFVGs();

    // Store last OBs for signal detection
    findNearestActiveOBs();
}

//+------------------------------------------------------------------+
//| Find Nearest Active Order Blocks                                 |
//+------------------------------------------------------------------+
void findNearestActiveOBs() {
    int obCount = ArraySize(g_orderBlocks);

    g_buyOBActive = false;
    g_sellOBActive = false;

    // Find nearest bullish OB
    for(int i = obCount - 1; i >= 0; i--) {
        if(g_orderBlocks[i].type == OB_BULLISH &&
           !g_orderBlocks[i].isMitigated &&
           g_orderBlocks[i].isValid) {

            g_lastBuyOB = g_orderBlocks[i];
            g_buyOBActive = true;
            break;
        }
    }

    // Find nearest bearish OB
    for(int i = obCount - 1; i >= 0; i--) {
        if(g_orderBlocks[i].type == OB_BEARISH &&
           !g_orderBlocks[i].isMitigated &&
           g_orderBlocks[i].isValid) {

            g_lastSellOB = g_orderBlocks[i];
            g_sellOBActive = true;
            break;
        }
    }
}

//+------------------------------------------------------------------+
//| Signal Detection                                                   |
//+------------------------------------------------------------------+

// Check Buy Signal
int checkBuySignal() {
    if(!g_buyOBActive) {
        return 0;  // No bullish OB available
    }

    // 1. Check if price in Bullish OB
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    bool priceInOB = (currentPrice >= g_lastBuyOB.lowPrice &&
                      currentPrice <= g_lastBuyOB.highPrice);

    if(!priceInOB) {
        return 0;  // Price not in OB zone
    }

    // 2. Check for price rejection (previous candle had wick into OB)
    bool hasRejection = checkPriceRejection(g_lastBuyOB, true);
    if(!hasRejection) {
        return 0;  // No rejection, wait
    }

    // 3. Confirmations
    int confirmations = 0;

    // FVG confirmation
    if(REQUIRE_FVG && confirmFVG(true)) {
        confirmations++;
        logInfo("Buy: FVG confirmation");
    }

    // BOS confirmation
    if(REQUIRE_BOS && confirmBOS(true)) {
        confirmations++;
        logInfo("Buy: BOS confirmation");
    }

    // HTF confirmation
    if(REQUIRE_HTF && confirmHTF(true)) {
        confirmations++;
        logInfo("Buy: HTF confirmation");
    }

    // News filter
    if(ENABLE_NEWS_FILTER && !checkNewsFilter()) {
        logWarning("Buy: News filter blocked");
        return 0;
    }

    // Check minimum confirmations
    if(confirmations < MIN_CONFIRMATIONS) {
        logInfo("Buy: Insufficient confirmations (" + IntegerToString(confirmations) + "/" + IntegerToString(MIN_CONFIRMATIONS) + ")");
        return confirmations * 30;  // Return partial signal strength
    }

    logInfo("Buy signal confirmed with " + IntegerToString(confirmations) + " confirmations");
    return 100;  // Full signal
}

// Check Sell Signal
int checkSellSignal() {
    if(!g_sellOBActive) {
        return 0;  // No bearish OB available
    }

    // 1. Check if price in Bearish OB
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    bool priceInOB = (currentPrice >= g_lastSellOB.lowPrice &&
                      currentPrice <= g_lastSellOB.highPrice);

    if(!priceInOB) {
        return 0;  // Price not in OB zone
    }

    // 2. Check for price rejection
    bool hasRejection = checkPriceRejection(g_lastSellOB, false);
    if(!hasRejection) {
        return 0;  // No rejection, wait
    }

    // 3. Confirmations
    int confirmations = 0;

    // FVG confirmation
    if(REQUIRE_FVG && confirmFVG(false)) {
        confirmations++;
        logInfo("Sell: FVG confirmation");
    }

    // BOS confirmation
    if(REQUIRE_BOS && confirmBOS(false)) {
        confirmations++;
        logInfo("Sell: BOS confirmation");
    }

    // HTF confirmation
    if(REQUIRE_HTF && confirmHTF(false)) {
        confirmations++;
        logInfo("Sell: HTF confirmation");
    }

    // News filter
    if(ENABLE_NEWS_FILTER && !checkNewsFilter()) {
        logWarning("Sell: News filter blocked");
        return 0;
    }

    // Check minimum confirmations
    if(confirmations < MIN_CONFIRMATIONS) {
        logInfo("Sell: Insufficient confirmations (" + IntegerToString(confirmations) + "/" + IntegerToString(MIN_CONFIRMATIONS) + ")");
        return confirmations * 30;
    }

    logInfo("Sell signal confirmed with " + IntegerToString(confirmations) + " confirmations");
    return 100;  // Full signal
}

//+------------------------------------------------------------------+
//| Confirmation Functions                                             |
//+------------------------------------------------------------------+

// Check Price Rejection (wick into OB)
bool checkPriceRejection(SMCOrderBlock &ob, bool isBuy) {
    // Check previous candle (bar 1)
    double prevOpen = iOpen(_Symbol, _Period, 1);
    double prevHigh = iHigh(_Symbol, _Period, 1);
    double prevLow = iLow(_Symbol, _Period, 1);
    double prevClose = iClose(_Symbol, _Period, 1);

    if(isBuy) {
        // Buy signal: Check for wick below OB high
        bool wickIntoOB = (prevLow < ob.highPrice && prevClose > ob.lowPrice);
        bool closedAboveOB = prevClose > ob.highPrice;
        return (wickIntoOB || closedAboveOB);
    } else {
        // Sell signal: Check for wick above OB low
        bool wickIntoOB = (prevHigh > ob.lowPrice && prevClose < ob.highPrice);
        bool closedBelowOB = prevClose < ob.lowPrice;
        return (wickIntoOB || closedBelowOB);
    }
}

// Confirm FVG Alignment
bool confirmFVG(bool isBuySignal) {
    int fvgCount = ArraySize(g_fvgs);
    if(fvgCount == 0) return false;

    ENUM_FVG_TYPE requiredType = isBuySignal ? FVG_BULLISH : FVG_BEARISH;

    for(int i = fvgCount - 1; i >= 0; i--) {
        if(g_fvgs[i].type == requiredType &&
           !g_fvgs[i].isFilled) {
            return true;  // Found matching unfilled FVG
        }
    }

    return false;
}

// Confirm BOS
bool confirmBOS(bool isBuySignal) {
    int breakCount = ArraySize(g_structureBreaks);
    if(breakCount == 0) return false;

    // Check for recent BOS supporting our direction
    for(int i = breakCount - 1; i >= MathMax(0, breakCount - 5); i--) {
        if(g_structureBreaks[i].type == STRUCTURE_BOS) {
            if(isBuySignal && g_structureBreaks[i].isHigh) {
                return true;  // Bullish BOS found
            } else if(!isBuySignal && !g_structureBreaks[i].isHigh) {
                return true;  // Bearish BOS found
            }
        }
    }

    return false;
}

// Confirm HTF Alignment
bool confirmHTF(bool isBuySignal) {
    // Get HTF swing data
    int htSwingHigh = findSwingHigh(0, SWING_BAR_COUNT, HIGHER_TF);
    int htSwingLow = findSwingLow(0, SWING_BAR_COUNT, HIGHER_TF);

    if(isBuySignal) {
        // For buy, HTF should show uptrend (higher swing highs)
        return (htSwingHigh >= 0);
    } else {
        // For sell, HTF should show downtrend (lower swing lows)
        return (htSwingLow >= 0);
    }
}

// Check News Filter (placeholder)
bool checkNewsFilter() {
    // TODO: Implement FF Calendar API integration
    // For now, return true (no filter)
    return true;
}

//+------------------------------------------------------------------+
//| Order Execution                                                 |
//+------------------------------------------------------------------+

// Execute Buy Trade
bool executeBuyTrade() {
    if(!validateRiskEntry()) {
        logError("Buy: Risk validation failed");
        return false;
    }

    double entryPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    double sl = calculateStopFromOB(g_lastBuyOB, ORDER_TYPE_BUY);
    double tp = calculateTakeProfit(entryPrice, sl, REWARD_RATIO);
    double lots = calculatePositionSize(entryPrice, sl, RISK_PER_TRADE);

    if(lots <= 0) {
        logError("Buy: Invalid lot size");
        return false;
    }

    MqlTradeRequest request = {};
    MqlTradeResult result = {};

    request.action = TRADE_ACTION_DEAL;
    request.symbol = _Symbol;
    request.volume = lots;
    request.type = ORDER_TYPE_BUY;
    request.price = entryPrice;
    request.sl = sl;
    request.tp = tp;
    request.deviation = 10;
    request.magic = EA_MAGIC;
    request.comment = "SMC Buy OB Entry";

    if(!OrderSend(request, result)) {
        logError("Buy order failed: " + IntegerToString(result.retcode));
        return false;
    }

    g_lastTradeTime = TimeCurrent();
    logInfo("BUY ORDER PLACED: Ticket=" + IntegerToString(result.order) +
              " Lots=" + DoubleToString(lots, 2) +
              " SL=" + formatPrice(sl) +
              " TP=" + formatPrice(tp));

    return true;
}

// Execute Sell Trade
bool executeSellTrade() {
    if(!validateRiskEntry()) {
        logError("Sell: Risk validation failed");
        return false;
    }

    double entryPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double sl = calculateStopFromOB(g_lastSellOB, ORDER_TYPE_SELL);
    double tp = calculateTakeProfit(entryPrice, sl, REWARD_RATIO);
    double lots = calculatePositionSize(entryPrice, sl, RISK_PER_TRADE);

    if(lots <= 0) {
        logError("Sell: Invalid lot size");
        return false;
    }

    MqlTradeRequest request = {};
    MqlTradeResult result = {};

    request.action = TRADE_ACTION_DEAL;
    request.symbol = _Symbol;
    request.volume = lots;
    request.type = ORDER_TYPE_SELL;
    request.price = entryPrice;
    request.sl = sl;
    request.tp = tp;
    request.deviation = 10;
    request.magic = EA_MAGIC;
    request.comment = "SMC Sell OB Entry";

    if(!OrderSend(request, result)) {
        logError("Sell order failed: " + IntegerToString(result.retcode));
        return false;
    }

    g_lastTradeTime = TimeCurrent();
    logInfo("SELL ORDER PLACED: Ticket=" + IntegerToString(result.order) +
              " Lots=" + DoubleToString(lots, 2) +
              " SL=" + formatPrice(sl) +
              " TP=" + formatPrice(tp));

    return true;
}

//+------------------------------------------------------------------+
//| Position Management                                               |
//+------------------------------------------------------------------+

// Update All Trailing Stops
void updateAllTrailingStops() {
    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                updateTrailingStop(PositionGetTicket(i));
            }
        }
    }
}

// Update Trailing Stop
void updateTrailingStop(ulong ticket) {
    if(!PositionSelectByTicket(ticket)) return;

    double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
    double currentSL = PositionGetDouble(POSITION_SL);
    ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);

    double currentPrice = (posType == POSITION_TYPE_BUY) ?
        SymbolInfoDouble(_Symbol, SYMBOL_BID) :
        SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    double profitPips = (currentPrice - openPrice) / getPipValue();
    if(posType == POSITION_TYPE_SELL) {
        profitPips = -profitPips;
    }

    // Only trail if we have profit
    if(profitPips < TRAIL_START_PIPS) {
        return;  // Not enough profit to trail
    }

    double trailDistance = TRAIL_DISTANCE_PIPS * getPipValue();
    double newSL;

    if(posType == POSITION_TYPE_BUY) {
        newSL = currentPrice - trailDistance;
        // Only move SL up (protect profit)
        if(newSL > currentSL && newSL > openPrice) {
            if(g_trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP))) {
                logInfo("Trail SL: " + IntegerToString(ticket) + " New SL=" + formatPrice(newSL));
            }
        }
    } else {
        newSL = currentPrice + trailDistance;
        // Only move SL down (protect profit)
        if(newSL < currentSL && newSL < openPrice) {
            if(g_trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP))) {
                logInfo("Trail SL: " + IntegerToString(ticket) + " New SL=" + formatPrice(newSL));
            }
        }
    }
}

// Check and Execute Partial TP
void checkPartialTP() {
    if(!ENABLE_PARTIAL_TP) return;

    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                // Check if partial TP should trigger
                if(shouldTriggerPartialTP(PositionGetTicket(i), PARTIAL_TP_PIPS)) {
                    executePartialClose(PositionGetTicket(i));
                }
            }
        }
    }
}

// Execute Partial Close
void executePartialClose(ulong ticket) {
    if(!PositionSelectByTicket(ticket)) return;

    double totalLots = PositionGetDouble(POSITION_VOLUME);
    double closeLots = calculatePartialLots(totalLots, PARTIAL_TP_PERCENT);

    if(closeLots <= 0 || closeLots >= totalLots) {
        logError("Invalid partial close lots");
        return;
    }

    ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
    double closePrice = (posType == POSITION_TYPE_BUY) ?
        SymbolInfoDouble(_Symbol, SYMBOL_BID) :
        SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    MqlTradeRequest request = {};
    MqlTradeResult result = {};

    request.action = TRADE_ACTION_DEAL;
    request.position = ticket;
    request.symbol = _Symbol;
    request.volume = closeLots;
    request.type = (posType == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
    request.price = closePrice;
    request.comment = "Partial TP Close";

    if(OrderSend(request, result)) {
        logInfo("PARTIAL CLOSE: Ticket=" + IntegerToString(ticket) +
                  " Lots=" + DoubleToString(closeLots, 2) +
                  " Price=" + formatPrice(closePrice));
    } else {
        logError("Partial close failed: " + IntegerToString(result.retcode));
    }
}

//+------------------------------------------------------------------+
//| Utility Functions                                                 |
//+------------------------------------------------------------------+
int CountPositions(ENUM_POSITION_TYPE posType) {
    int count = 0;
    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_TYPE) == posType &&
               PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                count++;
            }
        }
    }
    return count;
}

bool canOpenNewPosition() {
    int currentPositionCount = 0;
    double currentRisk = 0;

    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                currentPositionCount++;
                double posSL = PositionGetDouble(POSITION_SL);
                double posOpen = PositionGetDouble(POSITION_PRICE_OPEN);
                double posVolume = PositionGetDouble(POSITION_VOLUME);
                double riskAmount = MathAbs(posOpen - posSL) / getPipValue() * posVolume;
                currentRisk += riskAmount;
            }
        }
    }

    if(currentPositionCount >= MAX_POSITIONS) {
        logWarning("Max positions reached: " + IntegerToString(MAX_POSITIONS));
        return false;
    }

    double maxRisk = AccountInfoDouble(ACCOUNT_BALANCE) * (RISK_PER_TRADE / 100.0) * MAX_POSITIONS;
    if(currentRisk >= maxRisk) {
        logWarning("Maximum risk exposure reached");
        return false;
    }

    return true;
}

//+------------------------------------------------------------------+
