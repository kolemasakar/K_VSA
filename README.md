# K_VSA

Recovered MT4 analytical tools. GitHub main is the working source.

| Component | Source | Role |
| --- | --- | --- |
| Trade panel | [K_TradePanel_v1_info.mq4](MQL4/Experts/K_TradePanel_v1_info.mq4) | Expert Advisor for calculations only |
| VSA A+ | [VSA_APlus_Final_MT4.mq4](MQL4/Indicators/VSA_APlus_Final_MT4.mq4) | Chart indicator with seven signal buffers, trend, levels, scoring and alerts |

The components run independently. The panel accepts direction, level, entry and risk, calculates stop distance and volume, and draws entry, SL and TP. No order submission was found in either source.

## Installation and verification

1. Copy the MQL4 folder structure into the MT4 data folder. Open each MQ4 in MetaEditor and compile separately.
2. On a demo chart with D1 history, attach the EA from Experts and the indicator from Indicators. Leave automated trading disabled.
3. Check panel expansion, BUY/SELL, 10/15/20 percent stop selection, edits and line dragging. Compare risk and lot rounding against the symbol contract.
4. Check VSA labels and alerts on closed bars. Remove both tools and inspect the chart for leftover objects.

## Recovery status

- Original MT4 sources preserved byte for byte. Compilation and terminal tests pending.
- MT5 sources were absent. A native port remains open.
- [Recovery inventory](docs/RECOVERY.md) covers historical references and limitations. Use the source filenames above when older instructions disagree.
