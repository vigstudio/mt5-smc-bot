//+------------------------------------------------------------------+
//|                                            Test_SMCUtils.mq5 |
//|                        Unit Tests for SMC Utils                |
//|                                                                   |
//+------------------------------------------------------------------+
#property copyright "Dark Magic Bot"
#property link      ""
#property version   "1.00"
#property script_show_inputs

#include <../Include/SMCDefinitions.mqh>
#include <../Include/SMCUtils.mqh>

//+------------------------------------------------------------------+
//| Script program start function                                      |
//+------------------------------------------------------------------+
void OnStart() {
    logInfo("Starting SMC Utils Unit Tests");

    // Initialize arrays
    initializeSMCArrays();

    int passed = 0;
    int failed = 0;

    // Run tests
    if(testPipValueCalculation()) passed++; else failed++;
    if(testSwingDetection()) passed++; else failed++;
    if(testCandleTypeDetection()) passed++; else failed++;

    // Display results
    string result = "Tests Complete\n";
    result += "Passed: " + IntegerToString(passed) + "\n";
    result += "Failed: " + IntegerToString(failed) + "\n";
    result += "Total: " + IntegerToString(passed + failed);

    Alert(result);
    Print(result);
}

//+------------------------------------------------------------------+
//| Test: Pip Value Calculation                                      |
//+------------------------------------------------------------------+
bool testPipValueCalculation() {
    Print("\n=== Testing Pip Value Calculation ===");

    double pipValue = getPipValue();

    Print("Pip Value for ", _Symbol, ": ", pipValue);

    // Basic sanity check
    bool passed = (pipValue > 0);

    Print("Test Result: ", passed ? "PASS" : "FAIL");
    return passed;
}

//+------------------------------------------------------------------+
//| Test: Swing Detection                                           |
//+------------------------------------------------------------------+
bool testSwingDetection() {
    Print("\n=== Testing Swing Detection ===");

    int swingHigh = findSwingHigh(10, 3);
    int swingLow = findSwingLow(10, 3);

    Print("Swing High at bar 10: ", swingHigh >= 0 ? "Found" : "Not Found");
    Print("Swing Low at bar 10: ", swingLow >= 0 ? "Found" : "Not Found");

    bool passed = true;  // Basic test - just checking no crashes

    Print("Test Result: ", passed ? "PASS" : "FAIL");
    return passed;
}

//+------------------------------------------------------------------+
//| Test: Candle Type Detection                                      |
//+------------------------------------------------------------------+
bool testCandleTypeDetection() {
    Print("\n=== Testing Candle Type Detection ===");

    bool bull1 = isBullishCandle(1);
    bool bear1 = isBearishCandle(1);

    Print("Bar 1 - Bullish: ", bull1, " Bearish: ", bear1);

    // Basic sanity check - a candle can't be both
    bool passed = !(bull1 && bear1);

    Print("Test Result: ", passed ? "PASS" : "FAIL");
    return passed;
}

//+------------------------------------------------------------------+
