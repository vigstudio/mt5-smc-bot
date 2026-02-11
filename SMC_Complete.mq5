//+------------------------------------------------------------------+
//|                                    SMC_Complete.mq5    |
//|         Dark Magic Bot - All-in-One Version            |
//|         Indicator + EA trong 1 file dễ sử dụng      |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      "Dark Magic Bot - SMC Trading Bot"
#property version   "1.00"
#property description "Smart Money Concepts Trading Bot - Auto Draw Boxes & Intelligent Entry"
#property strict

// Chế độ hoạt động: EA có indicator buffers
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2

//--- Includes ---
#include <Trade/Trade.mqh>

//--- Buffers ---
double BuySignalBuffer[];
double SellSignalBuffer[];

//--- Input Parameters ---
input group "=== Chế Độ Hoạt Động ==="
input bool MODE_EA = true;                       // true=EA Tự động, false=Chỉ Indicator

// SMC Detection
input group "=== SMC Detection ==="
input ENUM_TIMEFRAMES PRIMARY_TF = PERIOD_M15;      // Timeframe chính (15m scalping)
input ENUM_TIMEFRAMES HIGHER_TF = PERIOD_H1;       // Timeframe cao cho MTF
input int SWING_BAR_COUNT = 3;                    // Số nến hai bên swing

// Order Block Settings
input group "=== Order Block Settings ==="
input int OB_MIN_SIZE_PIPS = 5;                    // Kích thước OB tối thiểu (pips)
input int OB_MAX_SIZE_PIPS = 30;                   // Kích thước OB tối đa (consolidation filter)
input int OB_LOOKBACK_BARS = 20;                    // Số nến quét lại
input bool OB_USE_VOLUME_FILTER = true;              // Bộ lọc volume

// FVG Settings
input group "=== FVG Settings ==="
input int FVG_MIN_SIZE_PIPS = 3;                    // Kích thước FVG tối thiểu

// Visual Settings
input group "=== Visual Settings ==="
input color COLOR_BULLISH_OB = clrLime;             // Màu Bullish OB
input color COLOR_BEARISH_OB = clrRed;               // Màu Bearish OB
input color COLOR_BULLISH_FVG = clrSpringGreen;       // Màu FVG bullish
input color COLOR_BEARISH_FVG = clrCrimson;         // Màu FVG bearish
input color COLOR_BOS = clrBlue;                     // Màu BOS
input color COLOR_CHOCH = clrOrange;                  // Màu CHoCH
input int BOX_TRANSPARENCY = 75;                    // Độ trong suốt hộp (0-255)
input bool SHOW_ORDER_BLOCKS = true;                  // Hiển thị Order Blocks
input bool SHOW_FVG = true;                         // Hiển thị FVG
input bool SHOW_BOS_CHOCH = true;                    // Hiển thị BOS/CHoCH
input bool SHOW_SWINGS = true;                       // Hiển thị Swing Points
input int MAX_ZONES_DISPLAY = 50;                    // Số vùng tối đa hiển thị

// Risk Management
input group "=== Quản Lý Rủi Ro ==="
input double RISK_PER_TRADE = 2.0;              // % rủi ro mỗi lệnh (Dũng cảm)
input double REWARD_RATIO = 2.0;                   // Tỷ lệ R:R (1:2)
input int MAX_POSITIONS = 3;                         // Số lệnh tối đa
input double DAILY_LOSS_LIMIT = 10.0;             // Giới hạn lỗ hàng ngày
input int MAX_SPREAD = 30;                          // Nệch bành chênh lệch tối đa

// Entry Settings
input group "=== Cài Đặt Vào Lệnh ==="
input int MIN_CONFIRMATIONS = 2;                     // Số xác nhận tối thiểu
input bool REQUIRE_FVG = true;                       // Yêu cầu FVG khớp lệnh
input bool REQUIRE_BOS = true;                       // Yêu cầu BOS xác nhận
input bool REQUIRE_HTF = false;                      // Yêu cầu khung thời gian cao

// Stop Loss Settings
input group "=== Cài Đặt Stop Loss ==="
input int STOP_DISTANCE_PIPS = 15;                   // Khoảng cách SL (scalping)
input int TRAIL_DISTANCE_PIPS = 10;                  // Khoảng cách trailing stop
input int TRAIL_START_PIPS = 15;                    // Khi nào bắt đầu trailing
input bool USE_HYBRID_SL = true;                    // Kết hợp: Cố định + Trailing

// Partial TP
input group "=== Chốt Lời Một Phần ==="
input bool ENABLE_PARTIAL_TP = true;                  // Bật chốt lời một phần
input double PARTIAL_TP_PERCENT = 0.5;               // Tỷ lệ chốt partial
input int PARTIAL_TP_PIPS = 15;                     // Khoảng cách partial TP

// News Filter
input group "=== Bộ Lọc Tin Tức ==="
input bool ENABLE_NEWS_FILTER = true;                  // Bật bộ lọc tin tức
input int NEWS_IMPACT_FILTER = 2;                    // Mức độ tác động tin

//+------------------------------------------------------------------+
//| Cấu Trúc Data Structures                                      |
//+------------------------------------------------------------------+

// Swing Point
struct SMCSwingPoint {
    datetime time;
    double price;
    int      barIndex;
    bool     isHigh;
    bool     isValid;
};

// Order Block
struct SMCOrderBlock {
    datetime startTime;
    double   openPrice;
    double   closePrice;
    double   highPrice;
    double   lowPrice;
    int       type;          // 0=None, 1=Bullish, 2=Bearish
    int       barIndex;
    bool      isValid;
    bool      isMitigated;
    string    objName;
};

// Fair Value Gap
struct SMCFairValueGap {
    datetime time;
    double   topPrice;
    double   bottomPrice;
    int       type;          // 0=None, 1=Bullish, 2=Bearish
    int       barIndex;
    bool      isFilled;
    string    objName;
};

// Structure Break
struct SMCStructureBreak {
    datetime time;
    double   price;
    int       type;          // 0=None, 1=BOS, 2=CHoCH
    bool      isHigh;
    string    objName;
};

// Global Arrays
SMCSwingPoint g_swings[];
SMCOrderBlock g_orderBlocks[];
SMCFairValueGap g_fvgs[];
SMCStructureBreak g_structureBreaks[];

// Signal tracking
SMCOrderBlock g_lastBuyOB;
SMCOrderBlock g_lastSellOB;
bool g_buyOBActive = false;
bool g_sellOBActive = false;

// Trade Management
CTrade g_trade;
datetime g_lastTradeTime = 0;
datetime g_dailyStartTime = 0;
double g_dailyStartBalance = 0;
double g_dailyPnL = 0.0;

// Magic Number
#define EA_MAGIC 20250211

//+------------------------------------------------------------------+
//| Helper Functions                                                |
//+------------------------------------------------------------------+

// Get pip value
double getPipValue() {
    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

    if(digits == 5 || digits == 3)
        return point * 10;
    else
        return point;
}

// Normalize price
double normalizePrice(double price) {
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    return NormalizeDouble(price, digits);
}

// Format price for display
string formatPrice(double price) {
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    return DoubleToString(price, digits);
}

// Get bar time
datetime getBarTime(int shift) {
    return iTime(_Symbol, _Period, shift);
}

// Check if new bar
datetime g_lastBarTime = 0;
bool isNewBar() {
    datetime currentBarTime = getBarTime(0);
    if(currentBarTime != g_lastBarTime) {
        g_lastBarTime = currentBarTime;
        return true;
    }
    return false;
}

// Check candle type
bool isBullishCandle(int shift) {
    return iClose(_Symbol, _Period, shift) > iOpen(_Symbol, _Period, shift);
}

bool isBearishCandle(int shift) {
    return iClose(_Symbol, _Period, shift) < iOpen(_Symbol, _Period, shift);
}

// Logging
void logInfo(string message) {
    Print("[SMC BOT] INFO: ", message);
}

void logWarning(string message) {
    Print("[SMC BOT] CẢNH BÁO: ", message);
}

void logError(string message) {
    Print("[SMC BOT] LỖI: ", message);
}

// Generate object name
string generateObjectName(string prefix, string type, int index) {
    return StringFormat("SMC_%s_%s_%d_%d", prefix, type, index, (int)TimeCurrent());
}

// Delete all SMC objects
void deleteAllSMCObjects() {
    ObjectsDeleteAll(0, "SMC_");
}

//+------------------------------------------------------------------+
//| Array Management                                                |
//+------------------------------------------------------------------+

void initializeSMCArrays() {
    ArrayResize(g_swings, 0);
    ArrayResize(g_orderBlocks, 0);
    ArrayResize(g_fvgs, 0);
    ArrayResize(g_structureBreaks, 0);
}

void clearSMCArrays() {
    ArrayFree(g_swings);
    ArrayFree(g_orderBlocks);
    ArrayFree(g_fvgs);
    ArrayFree(g_structureBreaks);
}

//+------------------------------------------------------------------+
//| Swing Detection                                                |
//+------------------------------------------------------------------+

// Find swing high
int findSwingHigh(int shift) {
    if(shift < SWING_BAR_COUNT + 1) return -1;

    double currentHigh = iHigh(_Symbol, _Period, shift);

    for(int i = 1; i <= SWING_BAR_COUNT; i++) {
        if(iHigh(_Symbol, _Period, shift + i) >= currentHigh)
            return -1;
        if(iHigh(_Symbol, _Period, shift - i) >= currentHigh)
            return -1;
    }

    return shift;
}

// Find swing low
int findSwingLow(int shift) {
    if(shift < SWING_BAR_COUNT + 1) return -1;

    double currentLow = iLow(_Symbol, _Period, shift);

    for(int i = 1; i <= SWING_BAR_COUNT; i++) {
        if(iLow(_Symbol, _Period, shift + i) <= currentLow)
            return -1;
        if(iLow(_Symbol, _Period, shift - i) <= currentLow)
            return -1;
    }

    return shift;
}

// Update all swing points
void updateAllSwings(int lookbackBars = 200) {
    int currentCount = ArraySize(g_swings);

    for(int i = SWING_BAR_COUNT + 1; i < lookbackBars - SWING_BAR_COUNT; i++) {
        int swingHighIdx = findSwingHigh(i);
        if(swingHighIdx >= 0) {
            SMCSwingPoint swing;
            swing.time = iTime(_Symbol, _Period, swingHighIdx);
            swing.price = iHigh(_Symbol, _Period, swingHighIdx);
            swing.barIndex = swingHighIdx;
            swing.isHigh = true;
            swing.isValid = true;

            ArrayResize(g_swings, currentCount + 1);
            g_swings[currentCount] = swing;
            currentCount++;
        }

        int swingLowIdx = findSwingLow(i);
        if(swingLowIdx >= 0) {
            SMCSwingPoint swing;
            swing.time = iTime(_Symbol, _Period, swingLowIdx);
            swing.price = iLow(_Symbol, _Period, swingLowIdx);
            swing.barIndex = swingLowIdx;
            swing.isHigh = false;
            swing.isValid = true;

            ArrayResize(g_swings, currentCount + 1);
            g_swings[currentCount] = swing;
            currentCount++;
        }
    }
}

//+------------------------------------------------------------------+
//| Order Block Functions                                              |
//+------------------------------------------------------------------+

// Find bullish order block (last bearish candle before up move)
SMCOrderBlock findBullishOB(int swingLowIndex) {
    SMCOrderBlock ob;
    ZeroMemory(ob);

    if(swingLowIndex < 0) {
        ob.isValid = false;
        return ob;
    }

    for(int i = swingLowIndex - 1; i > swingLowIndex - OB_LOOKBACK_BARS && i > 0; i--) {
        if(isBearishCandle(i)) {
            double candleRange = iHigh(_Symbol, _Period, i) - iLow(_Symbol, _Period, i);
            double pipValue = getPipValue();
            double rangePips = candleRange / pipValue;

            if(rangePips >= OB_MIN_SIZE_PIPS && rangePips <= OB_MAX_SIZE_PIPS) {
                if(OB_USE_VOLUME_FILTER) {
                    double avgVolume = 0;
                    for(int j = 1; j <= 20; j++) {
                        avgVolume += iVolume(_Symbol, _Period, i + j);
                    }
                    avgVolume /= 20;

                    if(iVolume(_Symbol, _Period, i) >= avgVolume * OB_MIN_VOLUME_RATIO) {
                        ob.startTime = iTime(_Symbol, _Period, i);
                        ob.openPrice = iOpen(_Symbol, _Period, i);
                        ob.closePrice = iClose(_Symbol, _Period, i);
                        ob.highPrice = iHigh(_Symbol, _Period, i);
                        ob.lowPrice = iLow(_Symbol, _Period, i);
                        ob.type = 1;
                        ob.barIndex = i;
                        ob.isValid = true;
                        ob.isMitigated = false;
                        ob.volume = iVolume(_Symbol, _Period, i);
                        ob.objName = generateObjectName("OB", "BULL", i);
                        break;
                    }
                }
            }
        }
    }

    return ob;
}

// Find bearish order block (last bullish candle before down move)
SMCOrderBlock findBearishOB(int swingHighIndex) {
    SMCOrderBlock ob;
    ZeroMemory(ob);

    if(swingHighIndex < 0) {
        ob.isValid = false;
        return ob;
    }

    for(int i = swingHighIndex - 1; i > swingHighIndex - OB_LOOKBACK_BARS && i > 0; i--) {
        if(isBullishCandle(i)) {
            double candleRange = iHigh(_Symbol, _Period, i) - iLow(_Symbol, _Period, i);
            double pipValue = getPipValue();
            double rangePips = candleRange / pipValue;

            if(rangePips >= OB_MIN_SIZE_PIPS && rangePips <= OB_MAX_SIZE_PIPS) {
                if(OB_USE_VOLUME_FILTER) {
                    double avgVolume = 0;
                    for(int j = 1; j <= 20; j++) {
                        avgVolume += iVolume(_Symbol, _Period, i + j);
                    }
                    avgVolume /= 20;

                    if(iVolume(_Symbol, _Period, i) >= avgVolume * OB_MIN_VOLUME_RATIO) {
                        ob.startTime = iTime(_Symbol, _Period, i);
                        ob.openPrice = iOpen(_Symbol, _Period, i);
                        ob.closePrice = iClose(_Symbol, _Period, i);
                        ob.highPrice = iHigh(_Symbol, _Period, i);
                        ob.lowPrice = iLow(_Symbol, _Period, i);
                        ob.type = 2;
                        ob.barIndex = i;
                        ob.isValid = true;
                        ob.isMitigated = false;
                        ob.volume = iVolume(_Symbol, _Period, i);
                        ob.objName = generateObjectName("OB", "BEAR", i);
                        break;
                    }
                }
            }
        }
    }

    return ob;
}

// Draw order block
void drawOrderBlock(SMCOrderBlock &ob) {
    color obColor = (ob.type == 1) ? COLOR_BULLISH_OB : COLOR_BEARISH_OB;

    double priceHigh, priceLow;
    if(ob.type == 1) {
        priceHigh = ob.highPrice;
        priceLow = ob.lowPrice;
    } else {
        priceHigh = ob.highPrice;
        priceLow = ob.lowPrice;
    }

    string objName = ob.objName;

    if(ObjectFind(0, objName) >= 0)
        ObjectDelete(0, objName);

    ObjectCreate(0, objName, OBJ_RECTANGLE, 0, ob.startTime, priceLow, TimeCurrent(), priceHigh);

    ObjectSetInteger(0, objName, OBJPROP_COLOR, obColor);
    ObjectSetInteger(0, objName, OBJPROP_FILL, true);
    ObjectSetInteger(0, objName, OBJPROP_BACK, true);
    ObjectSetInteger(0, objName, OBJPROP_STYLE, STYLE_SOLID);
    ObjectSetInteger(0, objName, OBJPROP_WIDTH, 1);
    ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, true);
    ObjectSetDouble(0, objName, OBJPROP_TRANSPARENCY, (double)BOX_TRANSPARENCY / 255.0);
}

// Check if OB is mitigated
bool isOBMitigated(SMCOrderBlock &ob) {
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    if(ob.type == 1) {
        return currentPrice < ob.lowPrice;
    } else {
        return currentPrice > ob.highPrice;
    }
}

// Update order blocks
void updateOrderBlocks() {
    int swingCount = ArraySize(g_swings);
    if(swingCount < 2) return;

    for(int i = 0; i < swingCount; i++) {
        SMCSwingPoint swing = g_swings[i];
        if(!swing.isValid) continue;

        SMCOrderBlock ob;
        if(swing.isHigh) {
            ob = findBearishOB(swing.barIndex);
        } else {
            ob = findBullishOB(swing.barIndex);
        }

        if(!ob.isValid) continue;

        bool exists = false;
        for(int j = 0; j < ArraySize(g_orderBlocks); j++) {
            if(g_orderBlocks[j].objName == ob.objName) {
                g_orderBlocks[j].isMitigated = isOBMitigated(g_orderBlocks[j]);
                exists = true;
                break;
            }
        }

        if(!exists && SHOW_ORDER_BLOCKS) {
            int newSize = ArraySize(g_orderBlocks) + 1;
            ArrayResize(g_orderBlocks, newSize);
            g_orderBlocks[newSize - 1] = ob;
            drawOrderBlock(ob);
        }
    }
}

//+------------------------------------------------------------------+
//| FVG Functions                                                    |
//+------------------------------------------------------------------+

// Check for bullish FVG
bool hasBullishFVG(int candleIndex) {
    double candle1High = iHigh(_Symbol, _Period, candleIndex);
    double candle3Low = iLow(_Symbol, _Period, candleIndex + 2);
    double pipValue = getPipValue();
    double gapSize = (candle3Low - candle1High) / pipValue;

    return (gapSize >= FVG_MIN_SIZE_PIPS);
}

// Check for bearish FVG
bool hasBearishFVG(int candleIndex) {
    double candle1Low = iLow(_Symbol, _Period, candleIndex);
    double candle3High = iHigh(_Symbol, _Period, candleIndex + 2);
    double pipValue = getPipValue();
    double gapSize = (candle1Low - candle3High) / pipValue;

    return (gapSize >= FVG_MIN_SIZE_PIPS);
}

// Draw FVG
void drawFVG(SMCFairValueGap &fvg) {
    color fvgColor = (fvg.type == 1) ? COLOR_BULLISH_FVG : COLOR_BEARISH_FVG;

    string objName = fvg.objName;

    if(ObjectFind(0, objName) >= 0)
        ObjectDelete(0, objName);

    ObjectCreate(0, objName, OBJ_RECTANGLE, 0, fvg.time, fvg.bottomPrice, TimeCurrent(), fvg.topPrice);

    ObjectSetInteger(0, objName, OBJPROP_COLOR, fvgColor);
    ObjectSetInteger(0, objName, OBJPROP_FILL, true);
    ObjectSetInteger(0, objName, OBJPROP_BACK, true);
    ObjectSetInteger(0, objName, OBJPROP_STYLE, STYLE_SOLID);
    ObjectSetInteger(0, objName, OBJPROP_WIDTH, 1);
    ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, true);
    ObjectSetDouble(0, objName, OBJPROP_TRANSPARENCY, (double)BOX_TRANSPARENCY / 255.0);
}

// Check if FVG is filled
bool isFVGFilled(SMCFairValueGap &fvg) {
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    if(fvg.type == 1) {
        return currentPrice <= fvg.topPrice && currentPrice >= fvg.bottomPrice;
    } else {
        return currentPrice >= fvg.bottomPrice && currentPrice <= fvg.topPrice;
    }
}

// Update FVGs
void updateFVGs() {
    int lookbackBars = 100;

    for(int i = 2; i < lookbackBars - 2; i++) {
        SMCFairValueGap fvg;
        ZeroMemory(fvg);

        if(hasBullishFVG(i)) {
            fvg.time = iTime(_Symbol, _Period, i + 2);
            fvg.bottomPrice = iHigh(_Symbol, _Period, i);
            fvg.topPrice = iLow(_Symbol, _Period, i + 2);
            fvg.type = 1;
            fvg.barIndex = i + 2;
            fvg.isFilled = false;
            fvg.objName = generateObjectName("FVG", "BULL", i);
        } else if(hasBearishFVG(i)) {
            fvg.time = iTime(_Symbol, _Period, i + 2);
            fvg.bottomPrice = iHigh(_Symbol, _Period, i + 2);
            fvg.topPrice = iLow(_Symbol, _Period, i + 2);
            fvg.type = 2;
            fvg.barIndex = i + 2;
            fvg.isFilled = false;
            fvg.objName = generateObjectName("FVG", "BEAR", i);
        }

        if(!fvg.isFilled) {
            bool exists = false;
            for(int j = 0; j < ArraySize(g_fvgs); j++) {
                if(g_fvgs[j].barIndex == fvg.barIndex && g_fvgs[j].type == fvg.type) {
                    g_fvgs[j].isFilled = isFVGFilled(g_fvgs[j]);
                    exists = true;
                    break;
                }
            }

            if(!exists && SHOW_FVG) {
                int newSize = ArraySize(g_fvgs) + 1;
                ArrayResize(g_fvgs, newSize);
                g_fvgs[newSize - 1] = fvg;
                drawFVG(fvg);
            }
        }
    }
}

//+------------------------------------------------------------------+
//| Structure Break Functions                                            |
//+------------------------------------------------------------------+

// Detect BOS
bool detectBOS(int &swingIndex, bool &isHighBreak) {
    int swingCount = ArraySize(g_swings);
    if(swingCount < 1) return false;

    SMCSwingPoint lastSwing = g_swings[swingCount - 1];
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    if(lastSwing.isHigh) {
        if(currentPrice > lastSwing.price) {
            swingIndex = swingCount - 1;
            isHighBreak = true;
            return true;
        }
    } else {
        if(currentPrice < lastSwing.price) {
            swingIndex = swingCount - 1;
            isHighBreak = false;
            return true;
        }
    }

    return false;
}

// Draw structure break
void drawStructureBreak(string objName, double price, color clr, string label) {
    if(ObjectFind(0, objName) >= 0)
        ObjectDelete(0, objName);

    datetime endTime = TimeCurrent() + PeriodSeconds() * 30;

    ObjectCreate(0, objName, OBJ_TREND, 0, iTime(_Symbol, _Period, 0), price, endTime);

    ObjectSetInteger(0, objName, OBJPROP_COLOR, clr);
    ObjectSetInteger(0, objName, OBJPROP_WIDTH, 2);
    ObjectSetInteger(0, objName, OBJPROP_STYLE, STYLE_SOLID);
    ObjectSetInteger(0, objName, OBJPROP_RAY_RIGHT, false);
    ObjectSetString(0, objName, OBJPROP_TEXT, label);
    ObjectSetInteger(0, objName, OBJPROP_ANCHOR, ANCHOR_LOWER);
}

// Update structure breaks
void updateStructureBreaks() {
    int swingIndex;
    bool isHighBreak;

    if(detectBOS(swingIndex, isHighBreak)) {
        SMCStructureBreak sb;
        sb.time = TimeCurrent();
        sb.price = g_swings[swingIndex].price;
        sb.type = 1; // BOS
        sb.isHigh = isHighBreak;
        sb.objName = generateObjectName("BOS", isHighBreak ? "HIGH" : "LOW", swingIndex);

        int newSize = ArraySize(g_structureBreaks) + 1;
        ArrayResize(g_structureBreaks, newSize);
        g_structureBreaks[newSize - 1] = sb;

        if(SHOW_BOS_CHOCH) {
            color clr = COLOR_BOS;
            string label = "BOS";
            drawStructureBreak(sb.objName, sb.price, clr, label);
        }
    }
}

//+------------------------------------------------------------------+
//| Signal Detection (EA Mode Only)                                   |
//+------------------------------------------------------------------+

// Find nearest active order blocks
void findNearestActiveOBs() {
    int obCount = ArraySize(g_orderBlocks);

    g_buyOBActive = false;
    g_sellOBActive = false;
    ZeroMemory(g_lastBuyOB);
    ZeroMemory(g_lastSellOB);

    for(int i = obCount - 1; i >= 0; i--) {
        if(g_orderBlocks[i].type == 1 && !g_orderBlocks[i].isMitigated && g_orderBlocks[i].isValid) {
            g_lastBuyOB = g_orderBlocks[i];
            g_buyOBActive = true;
        } else if(g_orderBlocks[i].type == 2 && !g_orderBlocks[i].isMitigated && g_orderBlocks[i].isValid) {
            g_lastSellOB = g_orderBlocks[i];
            g_sellOBActive = true;
        }
    }
}

// Check price rejection
bool checkPriceRejection(SMCOrderBlock &ob, bool isBuySignal) {
    double prevOpen = iOpen(_Symbol, _Period, 1);
    double prevHigh = iHigh(_Symbol, _Period, 1);
    double prevLow = iLow(_Symbol, _Period, 1);
    double prevClose = iClose(_Symbol, _Period, 1);

    if(isBuySignal) {
        bool wickIntoOB = (prevLow < ob.highPrice && prevClose > ob.lowPrice);
        bool closedAboveOB = prevClose > ob.highPrice;
        return (wickIntoOB || closedAboveOB);
    } else {
        bool wickIntoOB = (prevHigh > ob.lowPrice && prevClose < ob.highPrice);
        bool closedBelowOB = prevClose < ob.lowPrice;
        return (wickIntoOB || closedBelowOB);
    }
}

// Confirm FVG alignment
bool confirmFVG(bool isBuySignal) {
    int fvgCount = ArraySize(g_fvgs);
    if(fvgCount == 0) return false;

    int requiredType = isBuySignal ? 1 : 2;

    for(int i = fvgCount - 1; i >= 0; i--) {
        if(g_fvgs[i].type == requiredType && !g_fvgs[i].isFilled) {
            return true;
        }
    }

    return false;
}

// Confirm BOS
bool confirmBOS(bool isBuySignal) {
    int breakCount = ArraySize(g_structureBreaks);
    if(breakCount == 0) return false;

    for(int i = breakCount - 1; i >= MathMax(0, breakCount - 5); i--) {
        if(g_structureBreaks[i].type == 1) {
            if(isBuySignal && g_structureBreaks[i].isHigh) {
                return true;
            }
        } else if(!isBuySignal && !g_structureBreaks[i].isHigh) {
            return true;
        }
    }

    return false;
}

// Confirm HTF alignment
bool confirmHTF(bool isBuySignal) {
    int htSwingHigh = findSwingHigh(0, SWING_BAR_COUNT, HIGHER_TF);
    int htSwingLow = findSwingLow(0, SWING_BAR_COUNT, HIGHER_TF);

    if(isBuySignal) {
        return (htSwingHigh >= 0);
    } else {
        return (htSwingLow >= 0);
    }
}

// Check news filter (placeholder)
bool checkNewsFilter() {
    return true;
}

//+------------------------------------------------------------------+
//| Risk Management Functions                                         |
//+------------------------------------------------------------------+

// Calculate position size
double calculatePositionSize(double entryPrice, double stopLoss, double accountRiskPercent = RISK_PER_TRADE) {
    double balance = AccountInfoDouble(ACCOUNT_BALANCE);
    if(balance <= 0) {
        logError("Số dư không hợp lệ");
        return 0;
    }

    double riskAmount = balance * (accountRiskPercent / 100.0);
    double stopDistance = MathAbs(entryPrice - stopLoss);
    if(stopDistance <= 0) {
        logError("Khoảng cách SL không hợp lệ");
        return 0;
    }

    double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    if(tickValue <= 0) {
        logError("Giá tick không hợp lệ");
        return 0;
    }

    double pricePerLot = stopDistance / tickValue;
    double positionSize = riskAmount / pricePerLot;

    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    positionSize = MathFloor(positionSize / lotStep) * lotStep;

    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

    positionSize = MathMax(minLot, MathMin(maxLot, positionSize));
    positionSize = NormalizeDouble(positionSize, 2);

    return positionSize;
}

// Calculate stop loss from OB
double calculateStopFromOB(SMCOrderBlock &ob, int orderType) {
    double pipSize = getPipValue();
    int slBuffer = 10;

    if(orderType == 0 && ob.type == 1) {
        return ob.lowPrice - (slBuffer * pipSize);
    } else if(orderType == 1 && ob.type == 2) {
        return ob.highPrice + (slBuffer * pipSize);
    }

    double currentPrice = (orderType == 0) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
    return calculateStopLoss(currentPrice, orderType);
}

// Calculate stop loss
double calculateStopLoss(double entryPrice, int orderType) {
    double pipSize = getPipValue();

    if(orderType == 0) {
        return entryPrice - (STOP_DISTANCE_PIPS * pipSize);
    } else {
        return entryPrice + (STOP_DISTANCE_PIPS * pipSize);
    }
}

// Calculate take profit
double calculateTakeProfit(double entryPrice, double stopLoss, double riskRewardRatio = REWARD_RATIO) {
    double riskDistance = MathAbs(entryPrice - stopLoss);
    double rewardDistance = riskDistance * riskRewardRatio;

    if(entryPrice > stopLoss) {
        return entryPrice + rewardDistance;
    } else {
        return entryPrice - rewardDistance;
    }
}

// Validate risk before entry
bool validateRiskEntry() {
    long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
    if(spread > MAX_SPREAD) {
        logWarning("Nệch bành quá cao: " + IntegerToString(spread) + " points (max: " + IntegerToString(MAX_SPREAD) + ")");
        return false;
    }

    double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
    double requiredMargin = AccountInfoDouble(ACCOUNT_BALANCE) * 0.2; // Rough check
    if(requiredMargin > freeMargin * 0.5) {
        logWarning("Cảnh báo: Margin thấp");
    }

    if(checkDailyLossLimit()) {
        return false;
    }

    if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) {
        logError("Giao dịch không được phép");
        return false;
    }

    return true;
}

// Check daily loss limit
bool checkDailyLossLimit() {
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    MqlDateTime dailyDt;
    TimeToStruct(g_dailyStartTime, dailyDt);

    if(dt.day != dailyDt.day || dt.mon != dailyDt.mon || dt.year != dailyDt.year) {
        g_dailyStartTime = TimeCurrent();
        g_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
        g_dailyPnL = 0;
        return false;
    }

    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    g_dailyPnL = currentBalance - g_dailyStartBalance;
    double dailyPnLPercent = (g_dailyPnL / g_dailyStartBalance) * 100.0;

    if(dailyPnLPercent <= -DAILY_LOSS_LIMIT) {
        logWarning("Đạt giới hạn lỗ ngày: " + DoubleToString(dailyPnLPercent, 2) + "% (limit: " + DoubleToString(DAILY_LOSS_LIMIT) + "%)");
        return true;
    }

    return false;
}

// Check if can open new position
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
        logWarning("Đạt số lệnh tối đa: " + IntegerToString(MAX_POSITIONS));
        return false;
    }

    double maxRisk = AccountInfoDouble(ACCOUNT_BALANCE) * (RISK_PER_TRADE / 100.0) * MAX_POSITIONS;
    if(currentRisk >= maxRisk) {
        logWarning("Đạt giới hạn rủi ro");
        return false;
    }

    return true;
}

//+------------------------------------------------------------------+
//| Order Execution Functions                                         |
//+------------------------------------------------------------------+

// Execute buy trade
bool executeBuyTrade() {
    if(!validateRiskEntry()) {
        logError("BUY: Kiểm tra rủi ro thất bại");
        return false;
    }

    double entryPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    double sl = calculateStopFromOB(g_lastBuyOB, 0);
    double tp = calculateTakeProfit(entryPrice, sl, REWARD_RATIO);
    double lots = calculatePositionSize(entryPrice, sl, RISK_PER_TRADE);

    if(lots <= 0) {
        logError("BUY: Lot size không hợp lệ");
        return false;
    }

    MqlTradeRequest request;
    ZeroMemory(request);

    request.action = TRADE_ACTION_DEAL;
    request.symbol = _Symbol;
    request.volume = lots;
    request.type = ORDER_TYPE_BUY;
    request.price = entryPrice;
    request.sl = sl;
    request.tp = tp;
    request.deviation = 10;
    request.magic = EA_MAGIC;
    request.comment = "SMC BUY OB Entry";

    MqlTradeResult result;
    ZeroMemory(result);

    if(!OrderSend(request, result)) {
        logError("BUY lệnh thất bại: " + IntegerToString(result.retcode));
        return false;
    }

    g_lastTradeTime = TimeCurrent();
    logInfo("BUY LỆNH ĐÃ THỰC: Ticket=" + IntegerToString(result.order) + " Lots=" + DoubleToString(lots, 2) + " SL=" + formatPrice(sl) + " TP=" + formatPrice(tp));

    return true;
}

// Execute sell trade
bool executeSellTrade() {
    if(!validateRiskEntry()) {
        logError("SELL: Kiểm tra rủi ro thất bại");
        return false;
    }

    double entryPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double sl = calculateStopFromOB(g_lastSellOB, 1);
    double tp = calculateTakeProfit(entryPrice, sl, REWARD_RATIO);
    double lots = calculatePositionSize(entryPrice, sl, RISK_PER_TRADE);

    if(lots <= 0) {
        logError("SELL: Lot size không hợp lệ");
        return false;
    }

    MqlTradeRequest request;
    ZeroMemory(request);

    request.action = TRADE_ACTION_DEAL;
    request.symbol = _Symbol;
    request.volume = lots;
    request.type = ORDER_TYPE_SELL;
    request.price = entryPrice;
    request.sl = sl;
    request.tp = tp;
    request.deviation = 10;
    request.magic = EA_MAGIC;
    request.comment = "SMC SELL OB Entry";

    MqlTradeResult result;
    ZeroMemory(result);

    if(!OrderSend(request, result)) {
        logError("SELL lệnh thất bại: " + IntegerToString(result.retcode));
        return false;
    }

    g_lastTradeTime = TimeCurrent();
    logInfo("SELL LỆNH ĐÃ THỰC: Ticket=" + IntegerToString(result.order) + " Lots=" + DoubleToString(lots, 2) + " SL=" + formatPrice(sl) + " TP=" + formatPrice(tp));

    return true;
}

//+------------------------------------------------------------------+
//| Position Management Functions                                       |
//+------------------------------------------------------------------+

// Update all trailing stops
void updateAllTrailingStops() {
    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                updateTrailingStop(PositionGetTicket(i));
            }
        }
    }
}

// Update trailing stop
void updateTrailingStop(ulong ticket) {
    if(!PositionSelectByTicket(ticket)) return;

    double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
    double currentSL = PositionGetDouble(POSITION_SL);
    int posType = (int)PositionGetInteger(POSITION_TYPE);
    double currentPrice = (posType == 0) ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    double profitPips = (currentPrice - openPrice) / getPipValue();
    if(posType == 1) {
        profitPips = -profitPips;
    }

    if(profitPips < TRAIL_START_PIPS) {
        return;
    }

    double trailDistance = TRAIL_DISTANCE_PIPS * getPipValue();
    double newSL;

    if(posType == 0) {
        newSL = currentPrice - trailDistance;
        if(newSL > currentSL && newSL > openPrice) {
            if(g_trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP))) {
                logInfo("Trail SL BUY: " + IntegerToString(ticket) + " New SL=" + formatPrice(newSL));
            }
        }
    } else {
        newSL = currentPrice + trailDistance;
        if(newSL < currentSL && newSL < openPrice) {
            if(g_trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP))) {
                logInfo("Trail SL SELL: " + IntegerToString(ticket) + " New SL=" + formatPrice(newSL));
            }
        }
    }
}

// Check and execute partial TP
void checkPartialTP() {
    if(!ENABLE_PARTIAL_TP) return;

    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                if(shouldTriggerPartialTP(PositionGetTicket(i))) {
                    executePartialClose(PositionGetTicket(i));
                }
            }
        }
    }
}

// Check if should trigger partial TP
bool shouldTriggerPartialTP(ulong ticket) {
    if(!PositionSelectByTicket(ticket)) return false;

    double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
    int posType = (int)PositionGetInteger(POSITION_TYPE);
    double currentPrice = (posType == 0) ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    double profitPips = (currentPrice - openPrice) / getPipValue();
    if(posType == 1) {
        profitPips = -profitPips;
    }

    return (profitPips >= PARTIAL_TP_PIPS);
}

// Execute partial close
void executePartialClose(ulong ticket) {
    if(!PositionSelectByTicket(ticket)) return;

    double totalLots = PositionGetDouble(POSITION_VOLUME);
    double closeLots = NormalizeDouble(totalLots * PARTIAL_TP_PERCENT, 2);

    if(closeLots <= 0 || closeLots >= totalLots) {
        logError("Partial close: Số lots không hợp lệ");
        return;
    }

    int posType = (int)PositionGetInteger(POSITION_TYPE);
    double closePrice = (posType == 0) ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    MqlTradeRequest request;
    ZeroMemory(request);

    request.action = TRADE_ACTION_DEAL;
    request.position = ticket;
    request.symbol = _Symbol;
    request.volume = closeLots;
    request.type = (posType == 0) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
    request.price = closePrice;
    request.comment = "Partial TP Close";

    MqlTradeResult result;
    ZeroMemory(result);

    if(!OrderSend(request, result)) {
        logError("Partial close thất bại: " + IntegerToString(result.retcode));
    } else {
        logInfo("PARTIAL TP CHỐT: Ticket=" + IntegerToString(ticket) + " Lots=" + DoubleToString(closeLots, 2) + " Price=" + formatPrice(closePrice));
    }
}

// Count positions by type
int CountPositions(int posType) {
    int count = 0;
    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(PositionSelectByTicket(PositionGetTicket(i))) {
            if(PositionGetInteger(POSITION_TYPE) == posType && PositionGetInteger(POSITION_MAGIC) == EA_MAGIC) {
                count++;
            }
        }
    }
    return count;
}

//+------------------------------------------------------------------+
//| Initialization Functions                                           |
//+------------------------------------------------------------------+

// Initialize
int OnInit() {
    SetIndexBuffer(0, BuySignalBuffer, INDICATOR_DATA);
    SetIndexBuffer(1, SellSignalBuffer, INDICATOR_DATA);

    ArraySetAsSeries(BuySignalBuffer, true);
    ArraySetAsSeries(SellSignalBuffer, true);

    PlotIndexSetInteger(0, PLOT_DRAW_ARROW, 0, DRAW_NONE, 0, 0);
    PlotIndexSetInteger(1, PLOT_DRAW_ARROW, 1, DRAW_NONE, 0, 0);

    PlotIndexSetDouble(0, 0, EMPTY_VALUE);
    PlotIndexSetDouble(1, 1, EMPTY_VALUE);
    PlotIndexSetInteger(0, PLOT_ARROW_SHIFT, 0);
    PlotIndexSetInteger(1, PLOT_ARROW_SHIFT, 0);
    PlotIndexSetInteger(0, PLOT_LINE_WIDTH, 0);
    PlotIndexSetInteger(1, PLOT_LINE_WIDTH, 0);
    PlotIndexSetInteger(0, PLOT_ARROW_CODE, 0);
    PlotIndexSetInteger(1, PLOT_ARROW_CODE, 0);
    PlotIndexSetInteger(0, PLOT_ARROW_SHIFT, 0);
    PlotIndexSetInteger(1, PLOT_ARROW_SHIFT, 0);

    if(MODE_EA) {
        g_trade.SetExpertMagicNumber(EA_MAGIC);
        g_trade.SetDeviationInPoints(10);
        g_trade.SetTypeFilling(ORDER_FILLING_IOC);

        g_dailyStartTime = TimeCurrent();
        g_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    }

    initializeSMCArrays();

    logInfo("Khởi tạo thành công - Chế độ: " + (MODE_EA ? "EA Tự động" : "Chỉ Indicator"));

    return INIT_SUCCEEDED;
}

// Deinitialize
void OnDeinit(const int reason) {
    if(MODE_EA) {
        logInfo("EA tắt - Lý do: " + IntegerToString(reason));
        clearSMCArrays();
    }

    deleteAllSMCObjects();
}

//+------------------------------------------------------------------+
//| Main Processing Functions                                         |
//+------------------------------------------------------------------+

// Process EA mode
int processEAMode() {
    if(USE_HYBRID_SL) {
        updateAllTrailingStops();
    }

    if(ENABLE_PARTIAL_TP) {
        checkPartialTP();
    }

    if(!isNewBar()) {
        return 0;
    }

    updateSMCData();

    if(checkDailyLossLimit()) {
        logWarning("Đạt giới hạn lỗ ngày. Dừng giao dịch.");
        return 0;
    }

    if(!canOpenNewPosition()) {
        return 0;
    }

    int buySignal = checkBuySignal();
    int sellSignal = checkSellSignal();

    if(buySignal >= 100) {
        executeBuyTrade();
    } else if(sellSignal >= 100) {
        executeSellTrade();
    }

    return 0;
}

// Process indicator mode
int processIndicatorMode(int rates_total, const datetime &time[], const double &open[], const double &high[], const double &low[], const double &close[]) {
    if(TimeCurrent() - g_lastTradeTime < 10) {
        return rates_total;
    }
    g_lastTradeTime = TimeCurrent();

    updateAllSwings();

    if(SHOW_ORDER_BLOCKS) {
        updateOrderBlocks();
    }

    if(SHOW_FVG) {
        updateFVGs();
    }

    if(SHOW_BOS_CHOCH) {
        updateStructureBreaks();
    }

    cleanupOldZones();

    return rates_total;
}

// Update SMC data
void updateSMCData() {
    updateAllSwings();
    updateOrderBlocks();
    updateFVGs();
}

// Cleanup old zones
void cleanupOldZones() {
    int totalOBs = ArraySize(g_orderBlocks);
    int activeOBs = 0;

    for(int i = totalOBs - 1; i >= 0; i--) {
        if(g_orderBlocks[i].isMitigated) {
            ObjectDelete(0, g_orderBlocks[i].objName);

            for(int j = i; j < totalOBs - 1; j++) {
                g_orderBlocks[j] = g_orderBlocks[j + 1];
            }

            totalOBs--;
        } else {
            activeOBs++;
        }
    }

    int totalFVGs = ArraySize(g_fvgs);
    int activeFVGs = 0;

    for(int i = totalFVGs - 1; i >= 0; i--) {
        if(g_fvgs[i].isFilled) {
            ObjectDelete(0, g_fvgs[i].objName);

            for(int j = i; j < totalFVGs - 1; j++) {
                g_fvgs[j] = g_fvgs[j + 1];
            }

            totalFVGs--;
        } else {
            activeFVGs++;
        }
    }

    if(activeOBs > MAX_ZONES_DISPLAY) {
        int toRemove = activeOBs - MAX_ZONES_DISPLAY;
        for(int i = 0; i < toRemove; i++) {
            ObjectDelete(0, g_orderBlocks[i].objName);
        }

        ArrayResize(g_orderBlocks, ArraySize(g_orderBlocks) - toRemove);
    }

    if(activeFVGs > MAX_ZONES_DISPLAY) {
        int toRemove = activeFVGs - MAX_ZONES_DISPLAY;
        for(int i = 0; i < toRemove; i++) {
            ObjectDelete(0, g_fvgs[i].objName);
        }

        ArrayResize(g_fvgs, ArraySize(g_fvgs) - toRemove);
    }
}

// Draw swing points
void drawSwingPoints() {
    for(int i = 0; i < ArraySize(g_swings); i++) {
        if(!g_swings[i].isValid) continue;

        string objName = generateObjectName("SWING", g_swings[i].isHigh ? "HIGH" : "LOW", g_swings[i].barIndex);

        if(ObjectFind(0, objName) >= 0)
            ObjectDelete(0, objName);

        color clr = g_swings[i].isHigh ? clrDodgerBlue : clrTomato;
        int arrowCode = g_swings[i].isHigh ? 159 : 159;

        ObjectCreate(0, objName, OBJ_ARROW, 0, g_swings[i].time, g_swings[i].price);

        ObjectSetInteger(0, objName, OBJPROP_COLOR, clr);
        ObjectSetInteger(0, objName, OBJPROP_ARROWCODE, arrowCode);
        ObjectSetInteger(0, objName, OBJPROP_WIDTH, 2);
        ObjectSetInteger(0, objName, OBJPROP_ANCHOR, ANCHOR_CENTER);
        ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, false);
    }
}

//+------------------------------------------------------------------+
//| Main Calculation Function                                        |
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

    if(MODE_EA) {
        return processEAMode(rates_total);
    } else {
        BuySignalBuffer[0] = 0;
        SellSignalBuffer[0] = 0;
        return processIndicatorMode(rates_total, time, high, low, close);
    }
}
//+------------------------------------------------------------------+
