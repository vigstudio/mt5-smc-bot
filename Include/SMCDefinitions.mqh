//+------------------------------------------------------------------+
//| SMCDefinitions.mqh - Core Smart Money Concepts Definitions    |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      ""
#property version   "1.00"
#property strict

//+------------------------------------------------------------------+
//| Project Constants                                                  |
//+------------------------------------------------------------------+
#define PROJECT_VERSION "1.0.0"
#define PROJECT_NAME "Dark Magic Bot - SMC"
#define OBJ_PREFIX "SMC_"
#define EA_MAGIC 20250211

//+------------------------------------------------------------------+
//| Input Parameters - SMC Detection (User Configurable)                 |
//+------------------------------------------------------------------+
// Primary Timeframe
input group "=== Timeframe Settings ==="
input ENUM_TIMEFRAMES PRIMARY_TF = PERIOD_M15;      // Primary Timeframe (15m scalping)
input ENUM_TIMEFRAMES HIGHER_TF = PERIOD_H1;       // Higher Timeframe for MTF

// Swing Detection - Scalping: 3 bars for faster signals
input group "=== Swing Detection ==="
input int SWING_BAR_COUNT = 3;                    // Bars on each side for swing (scalping)

// Order Block Detection
input group "=== Order Block Settings ==="
input int OB_MIN_SIZE_PIPS = 5;                    // Min OB size in pips
input int OB_MAX_SIZE_PIPS = 30;                   // Max OB size (consolidation filter)
input int OB_LOOKBACK_BARS = 20;                    // Bars to look back for OB
input bool OB_USE_VOLUME_FILTER = true;              // Enhanced: Check volume on OB
input double OB_MIN_VOLUME_RATIO = 0.8;              // Min volume ratio for OB

// FVG Detection
input group "=== FVG Settings ==="
input int FVG_MIN_SIZE_PIPS = 3;                    // Min FVG size in pips (scalping)

// Object Colors
input group "=== Visual Settings ==="
input color COLOR_BULLISH_OB = clrLime;             // Bullish OB color
input color COLOR_BEARISH_OB = clrRed;               // Bearish OB color
input color COLOR_BULLISH_FVG = clrSpringGreen;       // Bullish FVG color
input color COLOR_BEARISH_FVG = clrCrimson;         // Bearish FVG color
input color COLOR_BOS = clrBlue;                     // BOS marker color
input color COLOR_CHOCH = clrOrange;                  // CHoCH marker color
input color COLOR_SWING_HIGH = clrDodgerBlue;         // Swing high color
input color COLOR_SWING_LOW = clrTomato;             // Swing low color
input int BOX_TRANSPARENCY = 75;                    // Box transparency (0-255)

// Show/Hide Options
input group "=== Display Options ==="
input bool SHOW_ORDER_BLOCKS = true;                  // Show Order Blocks
input bool SHOW_FVG = true;                         // Show Fair Value Gaps
input bool SHOW_BOS_CHOCH = true;                    // Show BOS/CHoCH
input bool SHOW_SWINGS = true;                       // Show Swing Points
input int MAX_ZONES_DISPLAY = 50;                    // Max zones to display

//+------------------------------------------------------------------+
//| Enumerations                                                      |
//+------------------------------------------------------------------+

// Order Block Types
enum ENUM_OB_TYPE {
    OB_NONE,        // No Order Block
    OB_BULLISH,     // Last bearish candle before up move
    OB_BEARISH      // Last bullish candle before down move
};

// Structure Break Types
enum ENUM_STRUCTURE_TYPE {
    STRUCTURE_NONE,
    STRUCTURE_BOS,      // Break of Structure (continuation)
    STRUCTURE_CHOCH     // Change of Character (reversal)
};

// FVG Types
enum ENUM_FVG_TYPE {
    FVG_NONE,
    FVG_BULLISH,    // Gap up
    FVG_BEARISH      // Gap down
};

// Signal Types
enum ENUM_SIGNAL_TYPE {
    SIGNAL_NONE,
    SIGNAL_BUY,
    SIGNAL_SELL
};

//+------------------------------------------------------------------+
//| Structures                                                        |
//+------------------------------------------------------------------+

// Swing Point Structure
struct SMCSwingPoint {
    datetime time;           // Time of swing
    double price;           // Price level
    int barIndex;          // Bar index
    bool isHigh;           // True = swing high, False = swing low
    bool isValid;          // Validation flag
};

// Order Block Structure
struct SMCOrderBlock {
    datetime startTime;      // OB candle start time
    double openPrice;       // OB candle open
    double closePrice;      // OB candle close
    double highPrice;       // OB candle high (zone top for bearish OB)
    double lowPrice;        // OB candle low (zone bottom for bullish OB)
    ENUM_OB_TYPE type;     // OB type
    int barIndex;          // OB candle index
    bool isValid;          // Valid OB flag
    bool isMitigated;      // Price has returned to OB
    double volume;         // OB candle volume (for enhanced filter)
    string objName;        // Object name for drawing
};

// Fair Value Gap Structure
struct SMCFairValueGap {
    datetime time;           // Time of FVG formation
    double topPrice;        // FVG top
    double bottomPrice;     // FVG bottom
    ENUM_FVG_TYPE type;     // FVG type
    int barIndex;          // Bar index where FVG formed
    bool isFilled;         // Price has filled the gap
    string objName;         // Object name for drawing
};

// Structure Break Structure
struct SMCStructureBreak {
    datetime time;           // Time of break
    double price;           // Break price level
    ENUM_STRUCTURE_TYPE type; // BOS or CHoCH
    bool isHigh;           // True = broke high, False = broke low
    string objName;         // Object name for drawing
};

// Price Rejection Structure (for enhanced OB validation)
struct SMCPriceRejection {
    bool hasWick;          // Previous candle had wick into OB
    double wickSize;        // Size of rejection wick
    bool closedOutside;     // Candle closed outside OB
};

//+------------------------------------------------------------------+
//| Global Arrays (for SMC elements)                                   |
//+------------------------------------------------------------------+
SMCSwingPoint g_swings[];
SMCOrderBlock g_orderBlocks[];
SMCFairValueGap g_fvgs[];
SMCStructureBreak g_structureBreaks[];

//+------------------------------------------------------------------+
//| Function Declarations                                               |
//+------------------------------------------------------------------+
void initializeSMCArrays();
void clearSMCArrays();
int findSwingHigh(int shift, int barCount);
int findSwingLow(int shift, int barCount);
bool isBullishCandle(int shift);
bool isBearishCandle(int shift);
double getPipValue(string symbol);
double normalizePrice(double price, string symbol);
string formatPrice(double price);
string generateObjectName(string prefix, string type, int index);
datetime getBarTime(int shift);
ENUM_TIMEFRAMES getCurrentTF();

//+------------------------------------------------------------------+
//| Array Initialization                                                |
//+------------------------------------------------------------------+
void initializeSMCArrays() {
    ArrayResize(g_swings, 0);
    ArrayResize(g_orderBlocks, 0);
    ArrayResize(g_fvgs, 0);
    ArrayResize(g_structureBreaks, 0);
}

//+------------------------------------------------------------------+
//| Array Clear                                                       |
//+------------------------------------------------------------------+
void clearSMCArrays() {
    ArrayFree(g_swings);
    ArrayFree(g_orderBlocks);
    ArrayFree(g_fvgs);
    ArrayFree(g_structureBreaks);
}

//+------------------------------------------------------------------+
//| Candle Type Checks                                                |
//+------------------------------------------------------------------+
bool isBullishCandle(int shift) {
    double close = iClose(_Symbol, _Period, shift);
    double open = iOpen(_Symbol, _Period, shift);
    return close > open;
}

bool isBearishCandle(int shift) {
    double close = iClose(_Symbol, _Period, shift);
    double open = iOpen(_Symbol, _Period, shift);
    return close < open;
}

//+------------------------------------------------------------------+
//| Price Utilities                                                   |
//+------------------------------------------------------------------+
double getPipValue(string symbol = NULL) {
    if(symbol == NULL) symbol = _Symbol;
    double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
    int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);

    // For most forex pairs: 1 pip = 10 points
    // For JPY pairs: 1 pip = 100 points (handled by point value)
    if(digits == 5 || digits == 3)
        return point * 10;
    else if(digits == 2 || digits == 1)
        return point;
    else
        return point * 10;  // Default for JPY
}

double normalizePrice(double price, string symbol = NULL) {
    if(symbol == NULL) symbol = _Symbol;
    int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
    return NormalizeDouble(price, digits);
}

string formatPrice(double price) {
    return DoubleToString(price, (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS));
}

//+------------------------------------------------------------------+
//| Time Utilities                                                    |
//+------------------------------------------------------------------+
datetime getBarTime(int shift) {
    return iTime(_Symbol, _Period, shift);
}

ENUM_TIMEFRAMES getCurrentTF() {
    return (ENUM_TIMEFRAMES)Period();
}

//+------------------------------------------------------------------+
//| Object Naming                                                     |
//+------------------------------------------------------------------+
string generateObjectName(string prefix, string type, int index) {
    return StringFormat("%s%s_%s_%d_%d", OBJ_PREFIX, prefix, type, index, (int)TimeCurrent());
}

//+------------------------------------------------------------------+
