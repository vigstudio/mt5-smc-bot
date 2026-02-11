//+------------------------------------------------------------------+
//|                                    SMC_Complete.mq5    |
//|         Dark Magic Bot - All-in-One Version            |
//|         Indicator + EA in single file                      |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      "Dark Magic Bot - SMC Trading Bot"
#property version   "1.00"
#property description "Smart Money Concepts Trading Bot - Auto Draw Boxes & Intelligent Entry"
#property strict

// Chế độ hoạt động: EA + Indicator
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2

//--- Buffers ---
double BuySignalBuffer[];
double SellSignalBuffer[];

//--- Parameters ---
input group "=== Chế Độ Hoạt Động ==="
input bool MODE_EA = true;                       // true=EA mode, false=Indicator only

// SMC Detection
input group "=== SMC Detection ==="
input ENUM_TIMEFRAMES PRIMARY_TF = PERIOD_M15;      // Primary Timeframe (15m scalping)
input ENUM_TIMEFRAMES HIGHER_TF = PERIOD_H1;       // Higher Timeframe for MTF
input int SWING_BAR_COUNT = 3;                    // Bars on each side for swing

// Order Block Settings
input group "=== Order Block Settings ==="
input int OB_MIN_SIZE_PIPS = 5;                    // Min OB size in pips
input int OB_MAX_SIZE_PIPS = 30;                   // Max OB size (consolidation filter)
input int OB_LOOKBACK_BARS = 20;                    // Bars to look back for OB
input bool OB_USE_VOLUME_FILTER = true;              // Enhanced: Check volume on OB
input double OB_MIN_VOLUME_RATIO = 0.8;              // Min volume ratio for OB

// FVG Settings
input group "=== FVG Settings ==="
input int FVG_MIN_SIZE_PIPS = 3;                    // Min FVG size in pips

// Visual Settings
input group "=== Visual Settings ==="
input color COLOR_BULLISH_OB = clrLime;             // Bullish OB color
input color COLOR_BEARISH_OB = clrRed;               // Bearish OB color
input color COLOR_BULLISH_FVG = clrSpringGreen;       // Bullish FVG color
input color COLOR_BEARISH_FVG = clrCrimson;         // Bearish FVG color
input color COLOR_BOS = clrBlue;                     // BOS marker color
input color COLOR_CHOCH = clrOrange;                  // CHoCH marker color
input int BOX_TRANSPARENCY = 75;                    // Box transparency (0-255)
input bool SHOW_ORDER_BLOCKS = true;                  // Show Order Blocks
input bool SHOW_FVG = true;                         // Show Fair Value Gaps
input bool SHOW_BOS_CHOCH = true;                    // Show BOS/CHoCH
input bool SHOW_SWINGS = true;                       // Show Swing Points
input int MAX_ZONES_DISPLAY = 50;                    // Max zones to display

// Risk Management
input group "=== Quản Lý Rủi Ro ==="
input double RISK_PER_TRADE = 2.0;              // % của balance mỗi lệnh (Aggressive)
input double REWARD_RATIO = 2.0;                   // Tỷ lệ Risk:Reward (2:1)
input int MAX_POSITIONS = 3;                         // Số lệnh tối đa cùng lúc
input double DAILY_LOSS_LIMIT = 10.0;              // Giới hạn lỗ hàng ngày (Aggressive)
input int MAX_SPREAD = 30;                          // Max spread (points)

// Entry Settings
input group "=== Cài Đặt Vào Lệnh ==="
input int MIN_CONFIRMATIONS = 2;                     // Số xác nhận tối thiểu (Balanced)
input bool REQUIRE_FVG = true;                       // Yêu cầu FVG khớp lệnh
input bool REQUIRE_BOS = true;                       // Yêu cầu BOS xác nhận
input bool REQUIRE_HTF = false;                      // Yêu cầu khung thời gian cao

// Stop Loss Settings
input group "=== Cài Đặt Stop Loss ==="
input int STOP_DISTANCE_PIPS = 15;                   // Khoảng cách SL cơ sở (scalping)
input int TRAIL_DISTANCE_PIPS = 10;                  // Khoảng cách trailing stop
input int TRAIL_START_PIPS = 15;                    // Khi nào bắt đầu trailing
input bool USE_HYBRID_SL = true;                    // Kết hợp: Fixed + Trailing

// Partial TP
input group "=== Chốt Lời Một Phần ==="
input bool ENABLE_PARTIAL_TP = true;                  // Bật chốt lời một phần
input double PARTIAL_TP_PERCENT = 0.5;               // % chốt tại partial TP
input int PARTIAL_TP_PIPS = 15;                     // Khoảng cách partial TP

// News Filter
input group "=== Bộ Lọc Tin Tức ==="
input bool ENABLE_NEWS_FILTER = true;                  // Bật bộ lọc tin tức
input int NEWS_IMPACT_FILTER = 2;                    // Mức độ tác động tin lọc (1-3)

//+------------------------------------------------------------------+
//| Global Variables                                                   |
//+------------------------------------------------------------------+
CTrade g_trade;
datetime g_lastBarTime = 0;
datetime g_lastUpdateTime = 0;

// Signal tracking
SMCOrderBlock g_lastBuyOB;
SMCOrderBlock g_lastSellOB;
bool g_buyOBActive = false;
bool g_sellOBActive = false;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                                |
//+------------------------------------------------------------------+
int OnInit() {
    SetIndexBuffer(0, BuySignalBuffer, INDICATOR_DATA);
    SetIndexBuffer(1, SellSignalBuffer, INDICATOR_DATA);

    PlotIndexSetInteger(0, PLOT_DRAW_NONE, 0, DRAW_NONE, 0, 0);
    PlotIndexSetInteger(1, PLOT_DRAW_NONE, 1, DRAW_NONE, 0, 0);

    // Set buffers as empty (no display)
    ArraySetAsSeries(BuySignalBuffer, true);
    ArraySetAsSeries(SellSignalBuffer, true);

    // Initialize EA mode
    if(MODE_EA) {
        // Initialize trade object
        g_trade.SetExpertMagicNumber(EA_MAGIC);
        g_trade.SetDeviationInPoints(10);
        g_trade.SetTypeFilling(ORDER_FILLING_IOC);

        // Initialize daily tracking
        g_dailyStartTime = TimeCurrent();
        g_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);

        // Initialize SMC arrays
        initializeSMCArrays();
    }

    logInfo("Khởi tạo thành công - Chế độ: " + (MODE_EA ? "EA (Tự động)" : "Indicator (Chỉ thị)"));

    return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                              |
//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
    if(MODE_EA) {
        logInfo("EA tắt - Lý do: " + IntegerToString(reason));
        clearSMCArrays();
    }

    // Clean up all objects
    deleteAllSMCObjects();

    logInfo("Đóng indicator/EA");
}

//+------------------------------------------------------------------+
//| Custom indicator iteration function                                   |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
              const int prev_calculated,
              const datetime &time[],
              const double &open[],
              const double &high[],
              const double &low[],
              const double &close[],
              const long &tick_volume[],
              const long &volume[],
              const int &spread[]) {

    // EA MODE - Process trades on each tick/new bar
    if(MODE_EA) {
        return processEAMode();
    }

    // INDICATOR MODE - Update visuals on new bar
    return processIndicatorMode(rates_total, time, high, low, close);
}

//+------------------------------------------------------------------+
//| EA Mode - Process Trading                                        |
//+------------------------------------------------------------------+
int processEAMode() {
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
        return rates_total;
    }

    // Update SMC data (swings, OBs, FVGs)
    updateSMCData();

    // Check daily loss limit
    if(checkDailyLossLimit()) {
        logWarning("Đạt giới hạn lỗ ngày. Dừng giao dịch.");
        return rates_total;
    }

    // Check max positions
    if(!canOpenNewPosition()) {
        return rates_total;
    }

    // Check for entry signals
    int buySignal = checkBuySignal();
    int sellSignal = checkSellSignal();

    if(buySignal >= 100) {
        executeBuyTrade();
    } else if(sellSignal >= 100) {
        executeSellTrade();
    }

    return rates_total;
}

//+------------------------------------------------------------------+
//| Indicator Mode - Update Visuals                                    |
//+------------------------------------------------------------------+
int processIndicatorMode(int rates_total, const datetime &time[], const double &high[], const double &low[], const double &close[]) {
    // Only update every 10 seconds to avoid lag
    if(TimeCurrent() - g_lastUpdateTime < 10) {
        return rates_total;
    }
    g_lastUpdateTime = TimeCurrent();

    // Update swing points
    updateAllSwings();

    // Update and draw Order Blocks
    if(SHOW_ORDER_BLOCKS) {
        updateOrderBlocks();
    }

    // Update and draw FVGs
    if(SHOW_FVG) {
        updateFVGs();
    }

    // Update and draw BOS/CHoCH
    if(SHOW_BOS_CHOCH) {
        updateStructureBreaks();
    }

    // Draw swing points
    if(SHOW_SWINGS) {
        drawSwingPoints();
    }

    // Clean up old zones
    cleanupOldZones();

    return rates_total;
}

//+------------------------------------------------------------------+
//| Signal Detection Functions (from original EA)                       |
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
        logInfo("BUY: Xác nhận FVG");
    }

    // BOS confirmation
    if(REQUIRE_BOS && confirmBOS(true)) {
        confirmations++;
        logInfo("BUY: Xác nhận BOS");
    }

    // HTF confirmation
    if(REQUIRE_HTF && confirmHTF(true)) {
        confirmations++;
        logInfo("BUY: Xác nhận khung cao");
    }

    // News filter
    if(ENABLE_NEWS_FILTER && !checkNewsFilter()) {
        logWarning("BUY: Bộ lọc tin chặn");
        return 0;
    }

    // Check minimum confirmations
    if(confirmations < MIN_CONFIRMATIONS) {
        logInfo("BUY: Chưa đủ xác nhận (" + IntegerToString(confirmations) + "/" + IntegerToString(MIN_CONFIRMATIONS) + ")");
        return confirmations * 30;  // Return partial signal strength
    }

    logInfo("TÍN HIỆU BUY: " + IntegerToString(confirmations) + " xác nhận");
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
        logInfo("SELL: Xác nhận FVG");
    }

    // BOS confirmation
    if(REQUIRE_BOS && confirmBOS(false)) {
        confirmations++;
        logInfo("SELL: Xác nhận BOS");
    }

    // HTF confirmation
    if(REQUIRE_HTF && confirmHTF(false)) {
        confirmations++;
        logInfo("SELL: Xác nhận khung cao");
    }

    // News filter
    if(ENABLE_NEWS_FILTER && !checkNewsFilter()) {
        logWarning("SELL: Bộ lọc tin chặn");
        return 0;
    }

    // Check minimum confirmations
    if(confirmations < MIN_CONFIRMATIONS) {
        logInfo("SELL: Chưa đủ xác nhận (" + IntegerToString(confirmations) + "/" + IntegerToString(MIN_CONFIRMATIONS) + ")");
        return confirmations * 30;
    }

    logInfo("TÍN HIỆU SELL: " + IntegerToString(confirmations) + " xác nhận");
    return 100;  // Full signal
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
    return true;  // For now, no filter
}

//+------------------------------------------------------------------+
//| Helper Functions                                                 |
//+------------------------------------------------------------------+

void logInfo(string message) {
    if(MODE_EA) {
        Print("[SMC BOT] INFO: ", message);
    }
}

void logWarning(string message) {
    if(MODE_EA) {
        Print("[SMC BOT] CẢNH BÁO: ", message);
    }
}

void logError(string message, int errorCode = 0) {
    if(MODE_EA) {
        Print("[SMC BOT] LỖI: ", message, " (", errorCode, ")");
    }
}

//+------------------------------------------------------------------+
