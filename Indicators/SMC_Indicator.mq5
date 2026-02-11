//+------------------------------------------------------------------+
//|                                               SMC_Indicator.mq5 |
//|                        Dark Magic Bot - Smart Money Concepts      |
//|                                                                   |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      ""
#property version   "1.00"
#property indicator_chart_window
#property indicator_plots 0
#property indicator_buffers 0

#include <../Include/SMCDefinitions.mqh>
#include <../Include/SMCUtils.mqh>

//+------------------------------------------------------------------+
//| Global Variables                                                   |
//+------------------------------------------------------------------+
int g_lastSwingCount = 0;
datetime g_lastUpdateTime = 0;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                                |
//+------------------------------------------------------------------+
int OnInit() {
    logInfo("Initializing SMC Indicator v" + PROJECT_VERSION);

    // Initialize arrays
    initializeSMCArrays();

    // Set indicator short name
    IndicatorSetString(INDICATOR_SHORTNAME, "SMC Indicator");

    logInfo("Initialization complete");

    return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                              |
//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
    logInfo("Deinitializing SMC Indicator. Reason: " + IntegerToString(reason));

    // Clean up all objects
    deleteAllSMCObjects();

    // Clear arrays
    clearSMCArrays();

    logInfo("Cleanup complete");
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

    // Check if new bar
    if(!isNewBar()) {
        return(rates_total);
    }

    // Only update every 10 seconds to avoid lag
    if(TimeCurrent() - g_lastUpdateTime < 10) {
        return(rates_total);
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

    return(rates_total);
}

//+------------------------------------------------------------------+
//| Update All Swing Points                                           |
//+------------------------------------------------------------------+
void updateAllSwings() {
    int currentCount = ArraySize(g_swings);

    // Only scan if swing count changed or empty
    if(currentCount == 0) {
        int found = updateSwingPoints(500);
        logInfo("Found " + IntegerToString(found) + " swing points");
    } else {
        // Check for new swings in recent bars
        int newSwings = updateSwingPoints(SWING_BAR_COUNT + 5);
        if(newSwings > 0) {
            logInfo("Found " + IntegerToString(newSwings) + " new swing points");
        }
    }
}

//+------------------------------------------------------------------+
//| Update Order Blocks                                               |
//+------------------------------------------------------------------+
void updateOrderBlocks() {
    int swingCount = ArraySize(g_swings);
    if(swingCount < 2) return;

    // Find Order Blocks from recent swing points
    for(int i = MathMax(0, swingCount - 10); i < swingCount; i++) {
        SMCSwingPoint swing = g_swings[i];

        if(!swing.isValid) continue;

        // Look for OB that matches this swing
        SMCOrderBlock ob;

        if(swing.isHigh) {
            // Swing high - look for bearish OB
            ob = findBearishOB(swing.barIndex);
        } else {
            // Swing low - look for bullish OB
            ob = findBullishOB(swing.barIndex);
        }

        // Check if OB already exists
        bool exists = false;
        for(int j = 0; j < ArraySize(g_orderBlocks); j++) {
            if(g_orderBlocks[j].objName == ob.objName) {
                exists = true;
                // Update mitigation status
                g_orderBlocks[j].isMitigated = isOBMitigated(g_orderBlocks[j]);
                break;
            }
        }

        // Add new OB if valid
        if(!exists && ob.isValid) {
            int size = ArraySize(g_orderBlocks);
            ArrayResize(g_orderBlocks, size + 1);
            g_orderBlocks[size] = ob;

            // Draw OB
            drawOrderBlock(ob);
        }
    }

    // Update mitigation status for all OBs
    for(int i = 0; i < ArraySize(g_orderBlocks); i++) {
        g_orderBlocks[i].isMitigated = isOBMitigated(g_orderBlocks[i]);
    }
}

//+------------------------------------------------------------------+
//| Draw Order Block                                                 |
//+------------------------------------------------------------------+
void drawOrderBlock(SMCOrderBlock &ob) {
    color obColor = (ob.type == OB_BULLISH) ? COLOR_BULLISH_OB : COLOR_BEARISH_OB;

    // Determine box boundaries
    double priceHigh, priceLow;

    if(ob.type == OB_BULLISH) {
        priceHigh = ob.highPrice;
        priceLow = ob.lowPrice;
    } else {
        priceHigh = ob.highPrice;
        priceLow = ob.lowPrice;
    }

    // Draw box from OB start to current time
    createBox(ob.objName, ob.startTime, priceLow, TimeCurrent(), priceHigh, obColor, BOX_TRANSPARENCY);

    // Add label
    string labelName = ob.objName + "_label";
    string labelText = (ob.type == OB_BULLISH) ? "Bull OB" : "Bear OB";
    createLabel(labelName, ob.startTime, priceHigh, labelText, obColor);
}

//+------------------------------------------------------------------+
//| Update FVGs                                                      |
//+------------------------------------------------------------------+
void updateFVGs() {
    int barsToCheck = 100;

    // Scan for FVG patterns
    for(int i = 2; i < barsToCheck; i++) {
        // Check for bullish FVG
        if(hasBullishFVG(i)) {
            SMCFairValueGap fvg = createBullishFVG(i);
            addFVGIfNew(fvg);
        }

        // Check for bearish FVG
        if(hasBearishFVG(i)) {
            SMCFairValueGap fvg = createBearishFVG(i);
            addFVGIfNew(fvg);
        }
    }

    // Update fill status
    for(int i = 0; i < ArraySize(g_fvgs); i++) {
        g_fvgs[i].isFilled = isFVGFilled(g_fvgs[i]);
    }
}

//+------------------------------------------------------------------+
//| Add FVG if New                                                  |
//+------------------------------------------------------------------+
void addFVGIfNew(SMCFairValueGap &fvg) {
    // Check if FVG already exists
    for(int i = 0; i < ArraySize(g_fvgs); i++) {
        if(g_fvgs[i].barIndex == fvg.barIndex && g_fvgs[i].type == fvg.type) {
            return;  // Already exists
        }
    }

    // Add new FVG
    int size = ArraySize(g_fvgs);
    ArrayResize(g_fvgs, size + 1);
    g_fvgs[size] = fvg;

    // Draw FVG
    drawFVG(fvg);
}

//+------------------------------------------------------------------+
//| Draw FVG                                                         |
//+------------------------------------------------------------------+
void drawFVG(SMCFairValueGap &fvg) {
    color fvgColor = (fvg.type == FVG_BULLISH) ? COLOR_BULLISH_FVG : COLOR_BEARISH_FVG;

    createBox(fvg.objName, fvg.time, fvg.bottomPrice, TimeCurrent(), fvg.topPrice, fvgColor, BOX_TRANSPARENCY);

    // Add label
    string labelName = fvg.objName + "_label";
    string labelText = (fvg.type == FVG_BULLISH) ? "FVG+" : "FVG-";
    createLabel(labelName, fvg.time, fvg.topPrice, labelText, fvgColor);
}

//+------------------------------------------------------------------+
//| Update Structure Breaks                                            |
//+------------------------------------------------------------------+
void updateStructureBreaks() {
    int swingIndex;
    bool isHighBreak;

    // Check for BOS
    if(detectBOS(swingIndex, isHighBreak)) {
        SMCStructureBreak bos;
        bos.time = TimeCurrent();
        bos.price = g_swings[swingIndex].price;
        bos.type = STRUCTURE_BOS;
        bos.isHigh = isHighBreak;
        bos.objName = generateObjectName("BOS", isHighBreak ? "HIGH" : "LOW", (int)TimeCurrent());

        // Add to array
        int size = ArraySize(g_structureBreaks);
        ArrayResize(g_structureBreaks, size + 1);
        g_structureBreaks[size] = bos;

        // Draw BOS
        drawStructureBreak(bos);

        logInfo("BOS detected at " + formatPrice(bos.price));
    }

    // Check for CHoCH
    if(detectCHoCH(swingIndex, isHighBreak)) {
        SMCStructureBreak choch;
        choch.time = TimeCurrent();
        choch.price = g_swings[swingIndex].price;
        choch.type = STRUCTURE_CHOCH;
        choch.isHigh = isHighBreak;
        choch.objName = generateObjectName("CHOCH", isHighBreak ? "HIGH" : "LOW", (int)TimeCurrent());

        // Add to array
        int size = ArraySize(g_structureBreaks);
        ArrayResize(g_structureBreaks, size + 1);
        g_structureBreaks[size] = choch;

        // Draw CHoCH
        drawStructureBreak(choch);

        logWarning("CHoCH detected at " + formatPrice(choch.price));
    }
}

//+------------------------------------------------------------------+
//| Draw Structure Break                                              |
//+------------------------------------------------------------------+
void drawStructureBreak(SMCStructureBreak &sb) {
    color sbColor = (sb.type == STRUCTURE_BOS) ? COLOR_BOS : COLOR_CHOCH;

    // Draw horizontal line at break level
    string lineName = sb.objName + "_line";
    datetime endTime = TimeCurrent() + PeriodSeconds() * 20;  // Extend 20 bars

    createTrendLine(lineName, sb.time, sb.price, endTime, sb.price, sbColor, 2);

    // Add marker
    string markerName = sb.objName + "_marker";
    string labelText = (sb.type == STRUCTURE_BOS) ? "BOS" : "CHoCH";
    createLabel(markerName, sb.time, sb.price, labelText, sbColor);
}

//+------------------------------------------------------------------+
//| Draw Swing Points                                                |
//+------------------------------------------------------------------+
void drawSwingPoints() {
    for(int i = 0; i < ArraySize(g_swings); i++) {
        SMCSwingPoint swing = g_swings[i];

        if(!swing.isValid) continue;

        string markerName = generateObjectName("SWING", swing.isHigh ? "HIGH" : "LOW", swing.barIndex);
        color markerColor = swing.isHigh ? COLOR_SWING_HIGH : COLOR_SWING_LOW;

        // Create marker
        createMarker(markerName, swing.time, swing.price, markerColor, swing.isHigh);
    }
}

//+------------------------------------------------------------------+
//| Cleanup Old Zones                                                |
//+------------------------------------------------------------------+
void cleanupOldZones() {
    int totalOBs = ArraySize(g_orderBlocks);
    int totalFVGs = ArraySize(g_fvgs);

    // Remove mitigated OBs
    int activeOBs = 0;
    for(int i = totalOBs - 1; i >= 0; i--) {
        if(g_orderBlocks[i].isMitigated) {
            // Delete object
            ObjectDelete(0, g_orderBlocks[i].objName);
            ObjectDelete(0, g_orderBlocks[i].objName + "_label");

            // Remove from array
            for(int j = i; j < totalOBs - 1; j++) {
                g_orderBlocks[j] = g_orderBlocks[j + 1];
            }
            ArrayResize(g_orderBlocks, totalOBs - 1);
            totalOBs--;
        } else {
            activeOBs++;
        }
    }

    // Remove filled FVGs
    int activeFVGs = 0;
    for(int i = totalFVGs - 1; i >= 0; i--) {
        if(g_fvgs[i].isFilled) {
            // Delete object
            ObjectDelete(0, g_fvgs[i].objName);
            ObjectDelete(0, g_fvgs[i].objName + "_label");

            // Remove from array
            for(int j = i; j < totalFVGs - 1; j++) {
                g_fvgs[j] = g_fvgs[j + 1];
            }
            ArrayResize(g_fvgs, totalFVGs - 1);
            totalFVGs--;
        } else {
            activeFVGs++;
        }
    }

    // Limit total zones displayed
    if(activeOBs > MAX_ZONES_DISPLAY) {
        // Remove oldest OBs
        int toRemove = activeOBs - MAX_ZONES_DISPLAY;
        for(int i = 0; i < toRemove; i++) {
            ObjectDelete(0, g_orderBlocks[i].objName);
            ObjectDelete(0, g_orderBlocks[i].objName + "_label");
        }

        // Shift array
        for(int i = 0; i < ArraySize(g_orderBlocks) - toRemove; i++) {
            g_orderBlocks[i] = g_orderBlocks[i + toRemove];
        }
        ArrayResize(g_orderBlocks, ArraySize(g_orderBlocks) - toRemove);
    }

    if(activeFVGs > MAX_ZONES_DISPLAY) {
        // Remove oldest FVGs
        int toRemove = activeFVGs - MAX_ZONES_DISPLAY;
        for(int i = 0; i < toRemove; i++) {
            ObjectDelete(0, g_fvgs[i].objName);
            ObjectDelete(0, g_fvgs[i].objName + "_label");
        }

        // Shift array
        for(int i = 0; i < ArraySize(g_fvgs) - toRemove; i++) {
            g_fvgs[i] = g_fvgs[i + toRemove];
        }
        ArrayResize(g_fvgs, ArraySize(g_fvgs) - toRemove);
    }
}

//+------------------------------------------------------------------+
