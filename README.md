# Dark Magic Bot - MT5 SMC Trading Bot

Smart Money Concepts (SMC) trading bot for MetaTrader 5 with auto-drawn indicator boxes and intelligent order entry.

## Version
**v1.0.0** - Initial Release

## Features

### Phase 1: Project Setup ✅
- [x] Directory structure following MT5 standards
- [x] Core SMC definitions (enums, structs, constants)
- [x] Utility functions for SMC operations
- [x] Git initialization

### Phase 2: SMC Indicator ✅
- [x] Swing point detection (3-bar for scalping)
- [x] Order Block detection with enhanced filters
- [x] Fair Value Gap (FVG) detection
- [x] Break of Structure (BOS) detection
- [x] Change of Character (CHoCH) detection
- [x] Auto-drawn boxes for OB and FVG
- [x] Multi-timeframe support (15m + 1H)
- [x] Configurable visual settings

### Phase 3: Intelligent Entry ✅
- [x] Risk management module
- [x] Signal confirmation logic (OB + FVG + BOS + HTF)
- [x] Order execution system
- [x] Position management (trailing stop, partial TP)
- [x] Daily loss limit tracking
- [x] Price rejection detection
- [ ] News filter (placeholder - TODO)

### Phase 4: Backtesting (TODO)
- [ ] Strategy Tester configuration
- [ ] Parameter optimization
- [ ] Performance metrics

## Installation

1. Copy all files to your MT5 MQL5 folder:
   ```
   Include/ → MQL5/Include/
   Indicators/SMC_Indicator.mq5 → MQL5/Indicators/
   Experts/SMC_TradingBot.mq5 → MQL5/Experts/
   ```

2. Open MetaEditor and compile `SMC_Indicator.mq5`

3. Attach indicator to chart (15m timeframe recommended)

## Parameters

### SMC Detection
- **PRIMARY_TF**: M15 (scalping)
- **HIGHER_TF**: H1 (multi-timeframe)
- **SWING_BAR_COUNT**: 3 (scalping - faster signals)
- **OB_MIN_SIZE_PIPS**: 5
- **OB_MAX_SIZE_PIPS**: 30 (consolidation filter)
- **OB_USE_VOLUME_FILTER**: true (enhanced)

### Visual Settings
- **COLOR_BULLISH_OB**: Lime
- **COLOR_BEARISH_OB**: Red
- **COLOR_BULLISH_FVG**: Spring Green
- **COLOR_BEARISH_FVG**: Crimson
- **BOX_TRANSPARENCY**: 75

### Risk Management (Validated)
- **RISK_PER_TRADE**: 2% (Aggressive)
- **REWARD_RATIO**: 2:1
- **MIN_CONFIRMATIONS**: 2 (Balanced)
- **USE_HYBRID_SL**: true (Fixed + Trailing)

## SMC Concepts

### Order Blocks (OB)
- **Bullish OB**: Last bearish candle before strong up move - buy zone
- **Bearish OB**: Last bullish candle before strong down move - sell zone
- **Mitigation**: OB invalid when price closes through it

### Fair Value Gaps (FVG)
- Price imbalance between 3 candles
- Bullish FVG: Gap up (buy zone)
- Bearish FVG: Gap down (sell zone)
- Filled when price trades through gap

### Structure Breaks
- **BOS (Break of Structure)**: Confirms trend continuation
- **CHoCH (Change of Character)**: Signals potential reversal

## Trading Strategy

### Entry Rules
1. Price enters Order Block zone
2. Price rejection from OB (wick test)
3. FVG alignment with entry direction
4. Structure break confirmation (BOS)
5. Multi-timeframe alignment (optional)

### Risk Management
- 2% risk per trade
- 2:1 minimum reward ratio
- Stop loss below/above OB
- Trailing stop after 15 pips profit
- Daily loss limit: 10%

## Current Status

- **Indicator**: ✅ Complete and ready for testing
- **EA**: ✅ Complete - Phase 3 implemented
- **Tests**: ✅ Basic test framework

## Next Steps

1. Test indicator on demo account (15m timeframe)
2. Validate SMC detection accuracy
3. Implement Phase 3 (Intelligent Entry)
4. Backtest and optimize parameters

## License

Proprietary - Dark Magic Bot

---

*Generated: 2026-02-11*
