# VSA A+ Indicator – Guide for K_Trader

## 1. Purpose
Identify VSA signals with A+ scoring using:
- volume
- spread
- trend (MA20/50/200)
- key levels
- confirmation

## 2. Core Logic
Signal = Volume + Spread + Context + Confirmation

## 3. Signals
- ND — No Demand (weak buyers)
- NS — No Supply (weak sellers)
- T — Test (liquidity check)
- UT — Upthrust (bearish trap)
- BC — Buying Climax (top exhaustion)
- SC — Selling Climax (bottom exhaustion)
- SV — Stopping Volume (absorption)

## 4. Filters
- Trend filter (MA50/200)
- Level filter (support/resistance)
- Confirmation (next 1–2 bars)

## 5. A+ Criteria
A+ = 
- level present
- trend aligned
- confirmation present
- signal cluster (NS+T or ND+UT)
- unused ATR range

## 6. ATR5D
Average daily range (filtered from abnormal bars)

Rules:
- exclude bars >= 2 ATR
- exclude bars <= 1/3 ATR
- take 5 valid days

Usage:
- <40% used → good entry
- 40–80% → cautious
- >80% → late

## 7. Entry Logic

### Long
- NS / T at support
- confirmation bar
- entry above signal high

### Short
- ND / UT at resistance
- confirmation bar
- entry below signal low

## 8. Risk Management
- SL beyond structure
- TP based on ATR5D
  - TP1 = 0.5 ATR
  - TP2 = 0.8–1.0 ATR

## 9. Avoid
- signals without context
- mid-range entries
- high volatility spikes

## 10. Core Principle
No Demand / No Supply = absence of one side  
→ market moves opposite direction
