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

## Files

| File | Mô tả | Lines |
|------|---------|-------|
| **SMC_Complete.mq5** | All-in-One: EA + Indicator | 460+ |

## Cách Sử Dụng

**Cách 1: File All-in-One (Khuyên dụng)**
1. Biên dịch file `SMC_Complete.mq5` → `SMC_Complete.ex5`
2. Copy vào thư mục MT5 Experts hoặc Indicators
3. Attach vào chart M15
4. Chọn chế độ EA trong đầu vào

**Cách 2: 5 File Riêng Làng**
1. Copy: Include/* → MT5/Include/
2. Attach: SMC_Indicator.mq5 vào chart trước
3. Attach: SMC_TradingBot.mq5 vào chart sau
4. Chọn Indicator only mode trong EA (MODE_EA = false)

## Cài Đặt Trên Bot

```
=== Chế Độ Hoạt Động ===
MODE_EA: true  → EA Tự động (việc_indicator_buffers)
                   false → Chỉ Indicator (không giao dịch)

=== SMC Detection ===
PRIMARY_TF: M15 (scalping - 15 phút)
HIGHER_TF: H1 (khung thời gian cao - 1 giờ)
SWING_BAR_COUNT: 3 (xuất định nhanh cho scalping)

=== Quản Lý Rủi Ro ===
RISK_PER_TRADE: 2.0 (Dũng cảm - 2% mỗi lệnh)
REWARD_RATIO: 2.0 (Tỷ lệ 1:2)
MAX_POSITIONS: 3 (Tối đa 3 lệnh)
DAILY_LOSS_LIMIT: 10.0 (Giới hạn lỗ 10%/ngày)
MAX_SPREAD: 30 (Nệg chênh lệch tối đa 30 points)

=== Cài Đặt Vào Lệnh ===
MIN_CONFIRMATIONS: 2 (Cần 2 xác nhận: FVG + BOS)
REQUIRE_FVG: true (Yêu cầu FVG khớp)
REQUIRE_BOS: true (Yêu cầu BOS xác nhận)

=== Stop Loss ===
STOP_DISTANCE_PIPS: 15 (Khoảng cách SL 15 pips)
TRAIL_DISTANCE_PIPS: 10 (Trailing cách 10 pips)
TRAIL_START_PIPS: 15 (Bắt đầu trailing sau 15 pips lời)
USE_HYBRID_SL: true (Kết hợp: Cố định + Trailing)
```

## Hướng Dẫn Sử Dụng

1. Biên dịch **SMC_Complete.mq5** thành **.ex5**
2. Copy vào **MT5/Experts/**
3. Mở chart **M15 EURUSD** (hoặc cặp khác)
4. Kéo file vào chart
5. EA tự động:
   - Vẽ chỉ bao (Order Block boxes)
   - Tìm tín hiệu vào lệnh
   - Quản lý rủi ro tự động
   - Trailing stop khi có lời

## License

Proprietary - Dark Magic Bot

---

*Updated: 2026-02-11*

## License

Proprietary - Dark Magic Bot

---

*Generated: 2026-02-11*
