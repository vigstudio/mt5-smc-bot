//+------------------------------------------------------------------+
//| SMCUtils.mqh - Utility Functions for SMC Trading Bot             |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      ""
#property version   "1.00"
#property strict

#include "SMCDefinitions.mqh"

//+------------------------------------------------------------------+
//| Global Variables                                                   |
//+------------------------------------------------------------------+
datetime g_lastBarTime = 0;
bool g_isNewBar = false;

//+------------------------------------------------------------------+
//| New Bar Detection                                                 |
//+------------------------------------------------------------------+
bool isNewBar() {
    datetime currentBarTime = getBarTime(0);
    if(currentBarTime != g_lastBarTime) {
        g_lastBarTime = currentBarTime;
        g_isNewBar = true;
        return true;
    }
    g_isNewBar = false;
    return false;
}

datetime getCurrentBarTime() {
    return getBarTime(0);
}

//+------------------------------------------------------------------+
//| Swing Point Detection                                             |
//+------------------------------------------------------------------+

// Find Swing High (current timeframe)
int findSwingHigh(int shift, int barCount = 3) {
    return findSwingHigh(shift, barCount, _Period);
}

// Find Swing High (with timeframe)
int findSwingHigh(int shift, int barCount, ENUM_TIMEFRAMES timeframe) {
    if(shift < barCount) return -1;

    double currentHigh = iHigh(_Symbol, timeframe, shift);

    // Check bars to the left
    for(int i = 1; i <= barCount; i++) {
        if(iHigh(_Symbol, timeframe, shift + i) >= currentHigh)
            return -1;  // Higher or equal bar found to left
    }

    // Check bars to the right
    for(int i = 1; i <= barCount; i++) {
        if(iHigh(_Symbol, timeframe, shift - i) >= currentHigh)
            return -1;  // Higher or equal bar found to right
    }

    return shift;  // Confirmed swing high
}

// Find Swing Low (current timeframe)
int findSwingLow(int shift, int barCount = 3) {
    return findSwingLow(shift, barCount, _Period);
}

// Find Swing Low (with timeframe)
int findSwingLow(int shift, int barCount, ENUM_TIMEFRAMES timeframe) {
    if(shift < barCount) return -1;

    double currentLow = iLow(_Symbol, timeframe, shift);

    // Check bars to the left
    for(int i = 1; i <= barCount; i++) {
        if(iLow(_Symbol, timeframe, shift + i) <= currentLow)
            return -1;  // Lower or equal bar found to left
    }

    // Check bars to the right
    for(int i = 1; i <= barCount; i++) {
        if(iLow(_Symbol, timeframe, shift - i) <= currentLow)
            return -1;  // Lower or equal bar found to right
    }

    return shift;  // Confirmed swing low
}

// Update All Swing Points
int updateSwingPoints(int lookbackBars = 500) {
    int foundCount = 0;

    // Scan historical bars for swings
    for(int i = SWING_BAR_COUNT + 1; i < lookbackBars - SWING_BAR_COUNT; i++) {
        // Check for swing high
        int swingHighIdx = findSwingHigh(i, SWING_BAR_COUNT);
        if(swingHighIdx >= 0) {
            addSwingPoint(swingHighIdx, true);
            foundCount++;
        }

        // Check for swing low
        int swingLowIdx = findSwingLow(i, SWING_BAR_COUNT);
        if(swingLowIdx >= 0) {
            addSwingPoint(swingLowIdx, false);
            foundCount++;
        }
    }

    return foundCount;
}

// Add Swing Point to Array
void addSwingPoint(int barIndex, bool isHigh) {
    SMCSwingPoint swing;
    swing.time = iTime(_Symbol, _Period, barIndex);
    swing.price = isHigh ? iHigh(_Symbol, _Period, barIndex) : iLow(_Symbol, _Period, barIndex);
    swing.barIndex = barIndex;
    swing.isHigh = isHigh;
    swing.isValid = true;

    int size = ArraySize(g_swings);
    ArrayResize(g_swings, size + 1);
    g_swings[size] = swing;
}

// Get Last Swing Point
SMCSwingPoint getLastSwingPoint(bool isHigh = NULL) {
    int size = ArraySize(g_swings);
    if(size == 0) {
        SMCSwingPoint empty;
        empty.isValid = false;
        return empty;
    }

    // If isHigh specified, find last of that type
    if(isHigh != NULL) {
        for(int i = size - 1; i >= 0; i--) {
            if(g_swings[i].isHigh == isHigh && g_swings[i].isValid)
                return g_swings[i];
        }
    }

    // Return last swing point
    return g_swings[size - 1];
}

//+------------------------------------------------------------------+
//| Object Drawing Functions                                           |
//+------------------------------------------------------------------+

// Create Rectangle Box (for OB/FVG)
bool createBox(string name, datetime time1, double price1, datetime time2, double price2, color clr) {
    // Delete if exists
    if(ObjectFind(0, name) >= 0)
        ObjectDelete(0, name);

    // Create rectangle
    if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, time1, price1, time2, price2)) {
        Print("Error creating box: ", GetLastError());
        return false;
    }

    // Set properties
    ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
    ObjectSetInteger(0, name, OBJPROP_FILL, true);
    ObjectSetInteger(0, name, OBJPROP_BACK, true);
    ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_SOLID);
    ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
    ObjectSetInteger(0, name, OBJPROP_SELECTABLE, true);
    ObjectSetString(0, name, OBJPROP_TOOLTIP, name);

    return true;
}

// Create Trend Line (for BOS/CHoCH)
bool createTrendLine(string name, datetime time1, double price1, datetime time2, double price2, color clr, int width = 2) {
    if(ObjectFind(0, name) >= 0)
        ObjectDelete(0, name);

    if(!ObjectCreate(0, name, OBJ_TREND, 0, time1, price1, time2, price2)) {
        Print("Error creating line: ", GetLastError());
        return false;
    }

    ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
    ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
    ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_SOLID);
    ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
    ObjectSetInteger(0, name, OBJPROP_SELECTABLE, true);

    return true;
}

// Create Label (for swing markers)
bool createLabel(string name, datetime time, double price, string text, color clr) {
    if(ObjectFind(0, name) >= 0)
        ObjectDelete(0, name);

    if(!ObjectCreate(0, name, OBJ_TEXT, 0, time, price)) {
        Print("Error creating label: ", GetLastError());
        return false;
    }

    ObjectSetString(0, name, OBJPROP_TEXT, text);
    ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
    ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 8);
    ObjectSetString(0, name, OBJPROP_FONT, "Arial");
    ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_LOWER);
    ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);

    return true;
}

// Create Marker (for swing points)
bool createMarker(string name, datetime time, double price, color clr, bool isUp) {
    if(ObjectFind(0, name) >= 0)
        ObjectDelete(0, name);

    int arrowCode = isUp ? 159 : 159;  // Circle marker

    if(!ObjectCreate(0, name, OBJ_ARROW, 0, time, price)) {
        Print("Error creating marker: ", GetLastError());
        return false;
    }

    ObjectSetInteger(0, name, OBJPROP_ARROWCODE, arrowCode);
    ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
    ObjectSetInteger(0, name, OBJPROP_WIDTH, 2);
    ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_CENTER);
    ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);

    return true;
}

//+------------------------------------------------------------------+
//| Object Cleanup Functions                                           |
//+------------------------------------------------------------------+

// Delete All SMC Objects
void deleteAllSMCObjects() {
    ObjectsDeleteAll(0, OBJ_PREFIX);
}

// Delete Objects by Type
void deleteObjectsByType(string type) {
    string prefix = OBJ_PREFIX + type;
    ObjectsDeleteAll(0, prefix);
}

//+------------------------------------------------------------------+
//| Order Block Functions                                              |
//+------------------------------------------------------------------+

// Find Bullish Order Block
SMCOrderBlock findBullishOB(int swingLowIndex) {
    SMCOrderBlock ob;
    ZeroMemory(ob);

    if(swingLowIndex < 0) {
        ob.isValid = false;
        return ob;
    }

    // Look back from swing low for last bearish candle
    for(int i = swingLowIndex - 1; i > swingLowIndex - OB_LOOKBACK_BARS && i > 0; i--) {
        if(isBearishCandle(i)) {
            // Found potential bullish OB
            ob.startTime = iTime(_Symbol, _Period, i);
            ob.openPrice = iOpen(_Symbol, _Period, i);
            ob.closePrice = iClose(_Symbol, _Period, i);
            ob.highPrice = iHigh(_Symbol, _Period, i);
            ob.lowPrice = iLow(_Symbol, _Period, i);
            ob.type = OB_BULLISH;
            ob.barIndex = i;
            ob.volume = iVolume(_Symbol, _Period, i);
            ob.isValid = true;
            ob.isMitigated = false;

            // Enhanced: Check OB size (consolidation filter)
            double obSize = (ob.highPrice - ob.lowPrice) / getPipValue();
            if(obSize > OB_MAX_SIZE_PIPS) {
                ob.isValid = false;
            }

            // Enhanced: Volume filter
            if(OB_USE_VOLUME_FILTER) {
                double avgVolume = getAverageVolume(20);
                if(ob.volume < avgVolume * OB_MIN_VOLUME_RATIO) {
                    ob.isValid = false;
                }
            }

            ob.objName = generateObjectName("OB", "BULL", i);
            break;
        }
    }

    return ob;
}

// Find Bearish Order Block
SMCOrderBlock findBearishOB(int swingHighIndex) {
    SMCOrderBlock ob;
    ZeroMemory(ob);

    if(swingHighIndex < 0) {
        ob.isValid = false;
        return ob;
    }

    // Look back from swing high for last bullish candle
    for(int i = swingHighIndex - 1; i > swingHighIndex - OB_LOOKBACK_BARS && i > 0; i--) {
        if(isBullishCandle(i)) {
            // Found potential bearish OB
            ob.startTime = iTime(_Symbol, _Period, i);
            ob.openPrice = iOpen(_Symbol, _Period, i);
            ob.closePrice = iClose(_Symbol, _Period, i);
            ob.highPrice = iHigh(_Symbol, _Period, i);
            ob.lowPrice = iLow(_Symbol, _Period, i);
            ob.type = OB_BEARISH;
            ob.barIndex = i;
            ob.volume = iVolume(_Symbol, _Period, i);
            ob.isValid = true;
            ob.isMitigated = false;

            // Enhanced: Check OB size
            double obSize = (ob.highPrice - ob.lowPrice) / getPipValue();
            if(obSize > OB_MAX_SIZE_PIPS) {
                ob.isValid = false;
            }

            // Enhanced: Volume filter
            if(OB_USE_VOLUME_FILTER) {
                double avgVolume = getAverageVolume(20);
                if(ob.volume < avgVolume * OB_MIN_VOLUME_RATIO) {
                    ob.isValid = false;
                }
            }

            ob.objName = generateObjectName("OB", "BEAR", i);
            break;
        }
    }

    return ob;
}

// Get Average Volume
double getAverageVolume(int bars) {
    double sum = 0;
    for(int i = 1; i <= bars; i++) {
        sum += iVolume(_Symbol, _Period, i);
    }
    return sum / bars;
}

// Check if Price is in OB Zone
bool isPriceInOB(SMCOrderBlock &ob) {
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    if(ob.type == OB_BULLISH) {
        // Bullish OB: Buy zone is from low to high
        return (currentPrice >= ob.lowPrice && currentPrice <= ob.highPrice);
    } else {
        // Bearish OB: Sell zone is from low to high
        return (currentPrice >= ob.lowPrice && currentPrice <= ob.highPrice);
    }
}

// Check if OB is Mitigated
bool isOBMitigated(SMCOrderBlock &ob) {
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    if(ob.type == OB_BULLISH) {
        // Bullish OB mitigated if price closes below
        return iClose(_Symbol, _Period, 0) < ob.lowPrice;
    } else {
        // Bearish OB mitigated if price closes above
        return iClose(_Symbol, _Period, 0) > ob.highPrice;
    }
}

//+------------------------------------------------------------------+
//| FVG Functions                                                    |
//+------------------------------------------------------------------+

// Check for Bullish FVG
bool hasBullishFVG(int candleIndex) {
    double candle1High = iHigh(_Symbol, _Period, candleIndex);
    double candle2High = iHigh(_Symbol, _Period, candleIndex + 1);
    double candle3Low = iLow(_Symbol, _Period, candleIndex + 2);

    // Gap exists if candle 1 high < candle 3 low (bullish thrust)
    double gapSize = (candle3Low - candle1High) / getPipValue();

    return (gapSize >= FVG_MIN_SIZE_PIPS);
}

// Check for Bearish FVG
bool hasBearishFVG(int candleIndex) {
    double candle1Low = iLow(_Symbol, _Period, candleIndex);
    double candle2Low = iLow(_Symbol, _Period, candleIndex + 1);
    double candle3High = iHigh(_Symbol, _Period, candleIndex + 2);

    // Gap exists if candle 1 low > candle 3 high (bearish thrust)
    double gapSize = (candle1Low - candle3High) / getPipValue();

    return (gapSize >= FVG_MIN_SIZE_PIPS);
}

// Create Bullish FVG Structure
SMCFairValueGap createBullishFVG(int candleIndex) {
    SMCFairValueGap fvg;
    ZeroMemory(fvg);

    fvg.time = iTime(_Symbol, _Period, candleIndex + 2);
    fvg.bottomPrice = iHigh(_Symbol, _Period, candleIndex);  // Candle 1 high
    fvg.topPrice = iLow(_Symbol, _Period, candleIndex + 2);  // Candle 3 low
    fvg.type = FVG_BULLISH;
    fvg.barIndex = candleIndex + 2;
    fvg.isFilled = false;
    fvg.objName = generateObjectName("FVG", "BULL", candleIndex);

    return fvg;
}

// Create Bearish FVG Structure
SMCFairValueGap createBearishFVG(int candleIndex) {
    SMCFairValueGap fvg;
    ZeroMemory(fvg);

    fvg.time = iTime(_Symbol, _Period, candleIndex + 2);
    fvg.bottomPrice = iHigh(_Symbol, _Period, candleIndex + 2);  // Candle 3 high
    fvg.topPrice = iLow(_Symbol, _Period, candleIndex);  // Candle 1 low
    fvg.type = FVG_BEARISH;
    fvg.barIndex = candleIndex + 2;
    fvg.isFilled = false;
    fvg.objName = generateObjectName("FVG", "BEAR", candleIndex);

    return fvg;
}

// Check if FVG is Filled
bool isFVGFilled(SMCFairValueGap &fvg) {
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    if(fvg.type == FVG_BULLISH) {
        // Bullish FVG filled when price trades into gap
        return currentPrice <= fvg.topPrice && currentPrice >= fvg.bottomPrice;
    } else {
        // Bearish FVG filled when price trades into gap
        return currentPrice >= fvg.bottomPrice && currentPrice <= fvg.topPrice;
    }
}

//+------------------------------------------------------------------+
//| Update Functions                                                  |
//+------------------------------------------------------------------+

// Update All Order Blocks
void updateOrderBlocks() {
    // Clear existing OB array
    ArrayResize(g_orderBlocks, 0);

    int swingCount = ArraySize(g_swings);
    if(swingCount < 2) return;

    // Find OBs from recent swing points
    for(int i = MathMax(0, swingCount - OB_LOOKBACK_BARS); i < swingCount; i++) {
        if(g_swings[i].isHigh) {
            // Swing high - look for bearish OB before it
            SMCOrderBlock ob = findBearishOB(g_swings[i].barIndex);
            if(ob.isValid) {
                int size = ArraySize(g_orderBlocks);
                ArrayResize(g_orderBlocks, size + 1);
                g_orderBlocks[size] = ob;

                // Draw OB if enabled
                if(SHOW_ORDER_BLOCKS && size < MAX_ZONES_DISPLAY) {
                    drawOrderBlock(ob);
                }
            }
        } else {
            // Swing low - look for bullish OB before it
            SMCOrderBlock ob = findBullishOB(g_swings[i].barIndex);
            if(ob.isValid) {
                int size = ArraySize(g_orderBlocks);
                ArrayResize(g_orderBlocks, size + 1);
                g_orderBlocks[size] = ob;

                // Draw OB if enabled
                if(SHOW_ORDER_BLOCKS && size < MAX_ZONES_DISPLAY) {
                    drawOrderBlock(ob);
                }
            }
        }
    }
}

// Update All FVGs
void updateFVGs() {
    // Clear existing FVG array
    ArrayResize(g_fvgs, 0);

    // Scan for FVGs in recent price history
    int lookback = OB_LOOKBACK_BARS * 2;
    for(int i = 2; i < lookback - 2; i++) {
        // Check for bullish FVG
        if(hasBullishFVG(i)) {
            SMCFairValueGap fvg = createBullishFVG(i);
            int size = ArraySize(g_fvgs);
            ArrayResize(g_fvgs, size + 1);
            g_fvgs[size] = fvg;

            // Draw FVG if enabled
            if(SHOW_FVG && size < MAX_ZONES_DISPLAY) {
                drawFVG(fvg);
            }
        }

        // Check for bearish FVG
        if(hasBearishFVG(i)) {
            SMCFairValueGap fvg = createBearishFVG(i);
            int size = ArraySize(g_fvgs);
            ArrayResize(g_fvgs, size + 1);
            g_fvgs[size] = fvg;

            // Draw FVG if enabled
            if(SHOW_FVG && size < MAX_ZONES_DISPLAY) {
                drawFVG(fvg);
            }
        }
    }
}

// Draw Order Block on Chart
void drawOrderBlock(SMCOrderBlock &ob) {
    if(!ob.isValid) return;

    color clr = (ob.type == OB_BULLISH) ? COLOR_BULLISH_OB : COLOR_BEARISH_OB;

    // Create rectangle for OB zone
    datetime endTime = ob.startTime + PeriodSeconds() * 50;
    createBox(ob.objName, ob.startTime, ob.highPrice, endTime, ob.lowPrice, clr);
}

// Draw FVG on Chart
void drawFVG(SMCFairValueGap &fvg) {
    color clr = (fvg.type == FVG_BULLISH) ? COLOR_BULLISH_FVG : COLOR_BEARISH_FVG;

    // Create rectangle for FVG zone
    datetime endTime = fvg.time + PeriodSeconds() * 50;
    createBox(fvg.objName, fvg.time, fvg.topPrice, endTime, fvg.bottomPrice, clr);
}

//+------------------------------------------------------------------+
//| Structure Break Functions                                          |
//+------------------------------------------------------------------+

// Detect Break of Structure (BOS)
bool detectBOS(int &swingIndex, bool &isHighBreak) {
    int swingCount = ArraySize(g_swings);
    if(swingCount < 2) return false;

    // Get last swing point
    SMCSwingPoint lastSwing = g_swings[swingCount - 1];
    if(!lastSwing.isValid) return false;

    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    // Check for BOS
    if(lastSwing.isHigh) {
        // Bullish BOS if price breaks above swing high
        if(currentPrice > lastSwing.price) {
            swingIndex = swingCount - 1;
            isHighBreak = true;
            return true;
        }
    } else {
        // Bearish BOS if price breaks below swing low
        if(currentPrice < lastSwing.price) {
            swingIndex = swingCount - 1;
            isHighBreak = false;
            return true;
        }
    }

    return false;
}

// Detect Change of Character (CHoCH)
bool detectCHoCH(int &swingIndex, bool &isHighBreak) {
    int swingCount = ArraySize(g_swings);
    if(swingCount < 4) return false;  // Need at least 4 swings for trend

    // Check if we have an established trend (at least 3 swings in same direction)
    int trendDirection = 0;  // 1 = uptrend, -1 = downtrend
    int consecutiveSwings = 0;

    for(int i = swingCount - 4; i < swingCount - 1; i++) {
        if(g_swings[i].isHigh) {
            if(trendDirection <= 0) {
                trendDirection = 1;
                consecutiveSwings = 1;
            } else {
                consecutiveSwings++;
            }
        } else {
            if(trendDirection >= 0) {
                trendDirection = -1;
                consecutiveSwings = 1;
            } else {
                consecutiveSwings++;
            }
        }
    }

    if(consecutiveSwings < 2) return false;  // No clear trend

    // Check for structure break against trend
    SMCSwingPoint lastSwing = g_swings[swingCount - 1];
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    // CHoCH: Break structure against established trend
    if(trendDirection == 1 && lastSwing.isHigh == false) {
        // Was uptrend, now breaking swing low
        if(currentPrice < lastSwing.price) {
            swingIndex = swingCount - 1;
            isHighBreak = false;
            return true;
        }
    } else if(trendDirection == -1 && lastSwing.isHigh == true) {
        // Was downtrend, now breaking swing high
        if(currentPrice > lastSwing.price) {
            swingIndex = swingCount - 1;
            isHighBreak = true;
            return true;
        }
    }

    return false;
}

//+------------------------------------------------------------------+
//| Logging Functions                                                 |
//+------------------------------------------------------------------+
void logInfo(string message) {
    Print("[" + PROJECT_NAME + "] INFO: ", message);
}

void logError(string message, int errorCode = 0) {
    if(errorCode > 0)
        Print("[" + PROJECT_NAME + "] ERROR(", errorCode, "): ", message);
    else
        Print("[" + PROJECT_NAME + "] ERROR: ", message);
}

void logWarning(string message) {
    Print("[" + PROJECT_NAME + "] WARN: ", message);
}

//+------------------------------------------------------------------+
