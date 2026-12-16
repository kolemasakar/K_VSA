//+------------------------------------------------------------------+
//|                    VSA_APlus_v1.01_MT4.mq4                       |
//|   v1.01 VSA indicator + HUD + ASCII labels + ATR5D              |
//+------------------------------------------------------------------+
#property strict
#property version "1.01"
#property description "VSA A+ v1.01 for MT4 | Score, trend, swing level price, confirmation and ATR5D"
#property indicator_chart_window
#property indicator_buffers 7

#property indicator_color1 DodgerBlue
#property indicator_color2 Red
#property indicator_color3 LimeGreen
#property indicator_color4 DarkOrange
#property indicator_color5 Crimson
#property indicator_color6 Magenta
#property indicator_color7 DeepSkyBlue

#property indicator_width1 1
#property indicator_width2 1
#property indicator_width3 1
#property indicator_width4 1
#property indicator_width5 1
#property indicator_width6 1
#property indicator_width7 1

double NoDemandBuffer[];
double BuyingClimaxBuffer[];
double NoSupplyBuffer[];
double TestBuffer[];
double UpthrustBuffer[];
double StoppingVolumeBuffer[];
double SellingClimaxBuffer[];

//-------------------- INPUTS ----------------------------------------
input int      VolMAPeriod                = 20;
input int      SpreadMAPeriod             = 20;

input double   LowVolumeFactor            = 0.70;
input double   VeryLowVolumeFactor        = 0.60;
input double   HighVolumeFactor           = 1.80;
input double   UltraHighVolumeFactor      = 2.20;

input double   NarrowSpreadFactor         = 0.75;
input double   WideSpreadFactor           = 1.35;

input int      FastMAPeriod               = 20;
input int      MidMAPeriod                = 50;
input int      SlowMAPeriod               = 200;
input int      MAMethod                   = MODE_SMA;
input int      MAPrice                    = PRICE_CLOSE;

input bool     UseTrendFilter             = true;
input bool     RequireMAAlignment         = false;

input bool     UseLevelFilter             = true;
input int      SwingLookback              = 3;
input int      LevelsToCheck              = 12;
input double   LevelDistanceATRFactor     = 0.35;

input int      ATRPeriod                  = 14;

// Arrow placement
input double   ArrowOffsetATRFactor       = 0.18;
input double   ArrowStackStepATRFactor    = 0.26;

// Text placement
input double   FontToATRFactor            = 0.20;
input double   TextToArrowGapFactor       = 0.60;
input double   MinTextGapATRFactor        = 0.08;
input double   PlusExtraATRFactor         = 0.10;

input bool     EnableAlerts               = true;
input bool     EnablePopupAlert           = true;
input bool     EnableSoundAlert           = true;
input string   SoundFileName              = "alert.wav";
input bool     AlertOnCurrentBar          = false;
input bool     OneAlertPerBar             = true;

input int      ExtremeLookback            = 7;
input bool     ClimaxOnlyAtExtremes       = true;

input bool     DrawTextLabels             = true;
input int      LabelFontSize              = 7;
input string   LabelFontName              = "Arial";
input bool     DeleteOldLabels            = true;
input int      MaxLabelBarsBack           = 300;

input bool     UseConfirmation            = true;
input bool     DrawScorePanel             = true;
input int      panelY                     = 70;

// ATR5D settings
input int      ATR5D_PeriodATR            = 14;
input int      ATR5D_BarsNeeded           = 5;
input int      ATR5D_MaxLookbackBars      = 60;

//-------------------- INTERNAL --------------------------------------
datetime lastAlertTimeND = 0;
datetime lastAlertTimeBC = 0;
datetime lastAlertTimeNS = 0;
datetime lastAlertTimeTS = 0;
datetime lastAlertTimeUT = 0;
datetime lastAlertTimeSV = 0;
datetime lastAlertTimeSC = 0;

//+------------------------------------------------------------------+
string TFToStr(int tf)
{
   if(tf == PERIOD_M1)   return "M1";
   if(tf == PERIOD_M5)   return "M5";
   if(tf == PERIOD_M15)  return "M15";
   if(tf == PERIOD_M30)  return "M30";
   if(tf == PERIOD_H1)   return "H1";
   if(tf == PERIOD_H4)   return "H4";
   if(tf == PERIOD_D1)   return "D1";
   if(tf == PERIOD_W1)   return "W1";
   if(tf == PERIOD_MN1)  return "MN";
   return IntegerToString(tf);
}

//+------------------------------------------------------------------+
string MakeObjName(string prefix, datetime t)
{
   return(prefix + "_" + Symbol() + "_" + TFToStr(Period()) + "_" + IntegerToString((int)t));
}

//+------------------------------------------------------------------+
void CreateOrMoveTextObject(string name, datetime t, double price, string text, color clr, int fontSize, bool placeAbove)
{
   if(ObjectFind(0, name) == -1)
   {
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price))
         return;
   }

   ObjectMove(0, name, 0, t, price);
   ObjectSetText(name, text, fontSize, LabelFontName, clr);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);

   if(placeAbove)
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_LOWER);
   else
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_UPPER);
}

//+------------------------------------------------------------------+
void DrawSignalText(string prefix, datetime t, double price, string text, color clr, bool placeAbove)
{
   if(!DrawTextLabels) return;
   CreateOrMoveTextObject(MakeObjName(prefix, t), t, price, text, clr, LabelFontSize, placeAbove);
}

//+------------------------------------------------------------------+
void CleanupOldLabels()
{
   if(!DeleteOldLabels) return;

   int secondsPerBar = PeriodSeconds();
   if(secondsPerBar <= 0) secondsPerBar = Period() * 60;

   datetime cutoff = (datetime)(TimeCurrent() - (secondsPerBar * MaxLabelBarsBack));

   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i);

      if(StringFind(name, "LBL_") == 0)
      {
         datetime t = (datetime)ObjectGetInteger(0, name, OBJPROP_TIME1);
         if(t == 0) t = (datetime)ObjectGetInteger(0, name, OBJPROP_TIME);
         if(t < cutoff)
            ObjectDelete(0, name);
      }
   }
}

//+------------------------------------------------------------------+
double AvgVolume(const long &tick_volume[], int shift, int period, int bars)
{
   if(shift + period >= bars) return(0.0);

   double sum = 0.0;
   int count = 0;

   for(int i = shift + 1; i <= shift + period; i++)
   {
      sum += (double)tick_volume[i];
      count++;
   }

   if(count == 0) return(0.0);
   return(sum / count);
}

//+------------------------------------------------------------------+
double AvgSpread(const double &high[], const double &low[], int shift, int period, int bars)
{
   if(shift + period >= bars) return(0.0);

   double sum = 0.0;
   int count = 0;

   for(int i = shift + 1; i <= shift + period; i++)
   {
      sum += (high[i] - low[i]);
      count++;
   }

   if(count == 0) return(0.0);
   return(sum / count);
}

//+------------------------------------------------------------------+
double GetATRValue(int shift)
{
   return(iATR(NULL, 0, ATRPeriod, shift));
}

//+------------------------------------------------------------------+
double GetMAValue(int period, int shift)
{
   return(iMA(NULL, 0, period, 0, MAMethod, MAPrice, shift));
}

//+------------------------------------------------------------------+
bool IsNearLevel(int shift, const double &high[], const double &low[], int bars, double &price)
{
   price = 0.0;
   if(!UseLevelFilter) return(true);

   double atr = GetATRValue(shift);
   if(atr <= 0.0) return(false);

   double tolerance = atr * LevelDistanceATRFactor;
   double priceMid  = (high[shift] + low[shift]) * 0.5;
   int found = 0;

   for(int i = shift + SwingLookback + 1; i < bars - SwingLookback - 1; i++)
   {
      bool isSwingHigh = true;
      bool isSwingLow  = true;

      for(int j = 1; j <= SwingLookback; j++)
      {
         if(high[i] <= high[i-j] || high[i] <= high[i+j]) isSwingHigh = false;
         if(low[i]  >= low[i-j]  || low[i]  >= low[i+j])  isSwingLow  = false;
      }

      if(isSwingHigh)
      {
         if(MathAbs(priceMid - high[i]) <= tolerance) { price = high[i]; return(true); }
         found++;
      }

      if(isSwingLow)
      {
         if(MathAbs(priceMid - low[i]) <= tolerance) { price = low[i]; return(true); }
         found++;
      }

      if(found >= LevelsToCheck) break;
   }

   return(false);
}

//+------------------------------------------------------------------+
double CalcFilteredATR5D()
{
   int count = 0;
   double sumRanges = 0.0;

   for(int shift = 1; shift <= ATR5D_MaxLookbackBars && count < ATR5D_BarsNeeded; shift++)
   {
      double hi  = iHigh(NULL, PERIOD_D1, shift);
      double lo  = iLow(NULL, PERIOD_D1, shift);
      double atr = iATR(NULL, PERIOD_D1, ATR5D_PeriodATR, shift);

      if(hi <= 0 || lo <= 0 || atr <= 0) continue;

      double range = hi - lo;
      bool isParanormal = (range >= 2.0 * atr) || (range <= atr / 3.0);

      if(isParanormal) continue;

      sumRanges += range;
      count++;
   }

   if(count < ATR5D_BarsNeeded) return(0.0);
   return(sumRanges / count);
}

//+------------------------------------------------------------------+
double GetTextGapPrice(double atr, bool confirmed)
{
   double fontHeight = atr * FontToATRFactor;
   double gap = fontHeight * TextToArrowGapFactor;

   if(gap < atr * MinTextGapATRFactor)
      gap = atr * MinTextGapATRFactor;

   if(confirmed)
      gap += atr * PlusExtraATRFactor;

   return(gap);
}

//+------------------------------------------------------------------+
void DrawOrUpdatePanel(int score, string trendText, bool nearLevel, bool confirmed, double atr5d, double levelPrice)
{
   if(!DrawScorePanel) return;

   string bgName     = "VSA_APlus_Score_BG";
   string scoreName  = "VSA_APlus_Score_Score";
   string trendName  = "VSA_APlus_Score_Trend";
   string levelName  = "VSA_APlus_Score_Level";
   string confName   = "VSA_APlus_Score_Confirm";
   string atr5Name   = "VSA_APlus_Score_ATR5D";
   string gradeName  = "VSA_APlus_Score_Grade";

   color scoreColor = clrDodgerBlue;
   if(score >= 70) scoreColor = clrLimeGreen;
   else if(score >= 50) scoreColor = clrGold;
   else scoreColor = clrTomato;

   color trendColor = clrDodgerBlue;
   if(trendText == "Bullish") trendColor = clrLimeGreen;
   else if(trendText == "Bearish") trendColor = clrTomato;

   color levelColor = nearLevel ? clrLimeGreen : clrSilver;
   color confColor  = confirmed ? clrLimeGreen : clrSilver;
   color atr5Color  = clrAqua;

   string gradeText = "C";
   color gradeColor = clrTomato;

   if(score >= 80)
   {
      gradeText = "A+";
      gradeColor = clrLimeGreen;
   }
   else if(score >= 65)
   {
      gradeText = "B";
      gradeColor = clrGold;
   }

   if(ObjectFind(0, bgName) == -1)
      if(!ObjectCreate(0, bgName, OBJ_RECTANGLE_LABEL, 0, 0, 0)) return;
   if(ObjectFind(0, scoreName) == -1)
      if(!ObjectCreate(0, scoreName, OBJ_LABEL, 0, 0, 0)) return;
   if(ObjectFind(0, trendName) == -1)
      if(!ObjectCreate(0, trendName, OBJ_LABEL, 0, 0, 0)) return;
   if(ObjectFind(0, levelName) == -1)
      if(!ObjectCreate(0, levelName, OBJ_LABEL, 0, 0, 0)) return;
   if(ObjectFind(0, confName) == -1)
      if(!ObjectCreate(0, confName, OBJ_LABEL, 0, 0, 0)) return;
   if(ObjectFind(0, atr5Name) == -1)
      if(!ObjectCreate(0, atr5Name, OBJ_LABEL, 0, 0, 0)) return;
   if(ObjectFind(0, gradeName) == -1)
      if(!ObjectCreate(0, gradeName, OBJ_LABEL, 0, 0, 0)) return;

   ObjectSetInteger(0, bgName, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, bgName, OBJPROP_XDISTANCE, 8);
   ObjectSetInteger(0, bgName, OBJPROP_YDISTANCE, panelY - 8);
   ObjectSetInteger(0, bgName, OBJPROP_XSIZE, 250);
   ObjectSetInteger(0, bgName, OBJPROP_YSIZE, 128);
   ObjectSetInteger(0, bgName, OBJPROP_BGCOLOR, clrBlack);
   ObjectSetInteger(0, bgName, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, bgName, OBJPROP_COLOR, clrDimGray);
   ObjectSetInteger(0, bgName, OBJPROP_BACK, false);
   ObjectSetInteger(0, bgName, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, bgName, OBJPROP_HIDDEN, true);

   string labels[6];
   labels[0] = scoreName;
   labels[1] = trendName;
   labels[2] = levelName;
   labels[3] = confName;
   labels[4] = atr5Name;
   labels[5] = gradeName;

   for(int j = 0; j < 6; j++)
   {
      ObjectSetInteger(0, labels[j], OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, labels[j], OBJPROP_BACK, false);
      ObjectSetInteger(0, labels[j], OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, labels[j], OBJPROP_HIDDEN, true);
      ObjectSetString(0, labels[j], OBJPROP_FONT, "Arial Bold");
   }

   ObjectSetInteger(0, scoreName, OBJPROP_XDISTANCE, 16);
   ObjectSetInteger(0, scoreName, OBJPROP_YDISTANCE, panelY);
   ObjectSetInteger(0, scoreName, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, scoreName, OBJPROP_COLOR, scoreColor);
   ObjectSetString(0, scoreName, OBJPROP_TEXT, "Score: " + IntegerToString(score) + "/100");

   ObjectSetInteger(0, trendName, OBJPROP_XDISTANCE, 16);
   ObjectSetInteger(0, trendName, OBJPROP_YDISTANCE, panelY + 18);
   ObjectSetInteger(0, trendName, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, trendName, OBJPROP_COLOR, trendColor);
   ObjectSetString(0, trendName, OBJPROP_TEXT, "Trend: " + trendText);

   ObjectSetInteger(0, levelName, OBJPROP_XDISTANCE, 16);
   ObjectSetInteger(0, levelName, OBJPROP_YDISTANCE, panelY + 36);
   ObjectSetInteger(0, levelName, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, levelName, OBJPROP_COLOR, levelColor);
   ObjectSetString(0, levelName, OBJPROP_TEXT, "Level: " + (!UseLevelFilter ? "Off" : (nearLevel ? "Yes, " + DoubleToString(levelPrice, Digits) : "No")));

   ObjectSetInteger(0, confName, OBJPROP_XDISTANCE, 16);
   ObjectSetInteger(0, confName, OBJPROP_YDISTANCE, panelY + 54);
   ObjectSetInteger(0, confName, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, confName, OBJPROP_COLOR, confColor);
   ObjectSetString(0, confName, OBJPROP_TEXT, "Confirm: " + (confirmed ? "Yes" : "No"));

   ObjectSetInteger(0, atr5Name, OBJPROP_XDISTANCE, 16);
   ObjectSetInteger(0, atr5Name, OBJPROP_YDISTANCE, panelY + 72);
   ObjectSetInteger(0, atr5Name, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, atr5Name, OBJPROP_COLOR, atr5Color);
   ObjectSetString(0, atr5Name, OBJPROP_TEXT, "ATR5D: " + DoubleToString(atr5d, Digits));

   ObjectSetInteger(0, gradeName, OBJPROP_XDISTANCE, 185);
   ObjectSetInteger(0, gradeName, OBJPROP_YDISTANCE, panelY + 18);
   ObjectSetInteger(0, gradeName, OBJPROP_FONTSIZE, 16);
   ObjectSetInteger(0, gradeName, OBJPROP_COLOR, gradeColor);
   ObjectSetString(0, gradeName, OBJPROP_TEXT, gradeText);
}

//+------------------------------------------------------------------+
int OnInit()
{
   IndicatorBuffers(7);

   SetIndexBuffer(0, NoDemandBuffer);
   SetIndexStyle(0, DRAW_ARROW);
   SetIndexArrow(0, 234);
   SetIndexLabel(0, "No Demand");

   SetIndexBuffer(1, BuyingClimaxBuffer);
   SetIndexStyle(1, DRAW_ARROW);
   SetIndexArrow(1, 234);
   SetIndexLabel(1, "Buying Climax");

   SetIndexBuffer(2, NoSupplyBuffer);
   SetIndexStyle(2, DRAW_ARROW);
   SetIndexArrow(2, 233);
   SetIndexLabel(2, "No Supply");

   SetIndexBuffer(3, TestBuffer);
   SetIndexStyle(3, DRAW_ARROW);
   SetIndexArrow(3, 233);
   SetIndexLabel(3, "Test");

   SetIndexBuffer(4, UpthrustBuffer);
   SetIndexStyle(4, DRAW_ARROW);
   SetIndexArrow(4, 234);
   SetIndexLabel(4, "Upthrust");

   SetIndexBuffer(5, StoppingVolumeBuffer);
   SetIndexStyle(5, DRAW_ARROW);
   SetIndexArrow(5, 233);
   SetIndexLabel(5, "Stopping Volume");

   SetIndexBuffer(6, SellingClimaxBuffer);
   SetIndexStyle(6, DRAW_ARROW);
   SetIndexArrow(6, 233);
   SetIndexLabel(6, "Selling Climax");

   ArrayInitialize(NoDemandBuffer, EMPTY_VALUE);
   ArrayInitialize(BuyingClimaxBuffer, EMPTY_VALUE);
   ArrayInitialize(NoSupplyBuffer, EMPTY_VALUE);
   ArrayInitialize(TestBuffer, EMPTY_VALUE);
   ArrayInitialize(UpthrustBuffer, EMPTY_VALUE);
   ArrayInitialize(StoppingVolumeBuffer, EMPTY_VALUE);
   ArrayInitialize(SellingClimaxBuffer, EMPTY_VALUE);

   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   ObjectDelete(0, "VSA_APlus_Score_BG");
   ObjectDelete(0, "VSA_APlus_Score_Score");
   ObjectDelete(0, "VSA_APlus_Score_Trend");
   ObjectDelete(0, "VSA_APlus_Score_Level");
   ObjectDelete(0, "VSA_APlus_Score_Confirm");
   ObjectDelete(0, "VSA_APlus_Score_ATR5D");
   ObjectDelete(0, "VSA_APlus_Score_Grade");

   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string objName = ObjectName(0, i);
      if(StringFind(objName, "LBL_") == 0)
         ObjectDelete(0, objName);
   }
}

//+------------------------------------------------------------------+
bool IsDownTrend(int shift)
{
   double ma20  = GetMAValue(FastMAPeriod, shift);
   double ma50  = GetMAValue(MidMAPeriod, shift);
   double ma200 = GetMAValue(SlowMAPeriod, shift);
   double closePrice = iClose(NULL, 0, shift);

   bool basic = (closePrice < ma50 && closePrice < ma200);
   if(!RequireMAAlignment) return basic;
   return (basic && ma20 < ma50 && ma50 < ma200);
}

//+------------------------------------------------------------------+
bool IsUpTrend(int shift)
{
   double ma20  = GetMAValue(FastMAPeriod, shift);
   double ma50  = GetMAValue(MidMAPeriod, shift);
   double ma200 = GetMAValue(SlowMAPeriod, shift);
   double closePrice = iClose(NULL, 0, shift);

   bool basic = (closePrice > ma50 && closePrice > ma200);
   if(!RequireMAAlignment) return basic;
   return (basic && ma20 > ma50 && ma50 > ma200);
}

//+------------------------------------------------------------------+
bool IsWeakCloseNearLow(double highPrice, double lowPrice, double closePrice)
{
   double spreadValue = highPrice - lowPrice;
   if(spreadValue <= 0.0) return(false);

   double closePos = (closePrice - lowPrice) / spreadValue;
   return(closePos < 0.35);
}

//+------------------------------------------------------------------+
bool UpBar(const double &close[], int i)   { return(close[i] > close[i+1]); }
bool DownBar(const double &close[], int i) { return(close[i] < close[i+1]); }

//+------------------------------------------------------------------+
bool IsLocalHighExtreme(const double &high[], int i, int bars, int lookback)
{
   if(i - lookback < 0) return(false);
   if(i + lookback >= bars) return(false);

   for(int j = 1; j <= lookback; j++)
      if(high[i] < high[i-j] || high[i] < high[i+j]) return(false);

   return(true);
}

//+------------------------------------------------------------------+
bool IsLocalLowExtreme(const double &low[], int i, int bars, int lookback)
{
   if(i - lookback < 0) return(false);
   if(i + lookback >= bars) return(false);

   for(int j = 1; j <= lookback; j++)
      if(low[i] > low[i-j] || low[i] > low[i+j]) return(false);

   return(true);
}

//+------------------------------------------------------------------+
bool ConfirmNoDemand(const double &close[], const double &low[], int i)
{
   if(i <= 0) return(false);
   return(close[i-1] < low[i]);
}

//+------------------------------------------------------------------+
bool ConfirmNoSupply(const double &close[], const double &high[], int i)
{
   if(i <= 0) return(false);
   return(close[i-1] > high[i]);
}

//+------------------------------------------------------------------+
bool ConfirmTest(const double &close[], const double &high[], int i)
{
   if(i <= 0) return(false);
   return(close[i-1] > high[i]);
}

//+------------------------------------------------------------------+
bool ConfirmUpthrust(const double &close[], const double &low[], int i)
{
   if(i <= 0) return(false);
   return(close[i-1] < low[i]);
}

//+------------------------------------------------------------------+
void FireAlert(string signalName, datetime barTime, double price, datetime &lastSignalTime)
{
   if(!EnableAlerts) return;
   if(OneAlertPerBar && lastSignalTime == barTime) return;

   string msg = Symbol() + " " + TFToStr(Period()) + " " + signalName + " at " + DoubleToString(price, Digits);

   if(EnablePopupAlert) Alert(msg);
   if(EnableSoundAlert) PlaySound(SoundFileName);

   lastSignalTime = barTime;
}

//+------------------------------------------------------------------+
int CalcAPlusScore(int shift, bool nearLevel, bool downTrend, bool upTrend, bool confirmed, double atr)
{
   int score = 0;

   if(nearLevel) score += 25;
   if(downTrend || upTrend) score += 20;
   if(confirmed) score += 25;

   double ma20  = GetMAValue(FastMAPeriod, shift);
   double ma50  = GetMAValue(MidMAPeriod, shift);
   double ma200 = GetMAValue(SlowMAPeriod, shift);
   double c = iClose(NULL, 0, shift);

   if((c < ma20 && c < ma50 && c < ma200) || (c > ma20 && c > ma50 && c > ma200))
      score += 15;

   if(atr > 0.0) score += 15;
   if(score > 100) score = 100;
   return(score);
}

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
                const int &spread[])
{
   int minBars = MathMax(MathMax(VolMAPeriod, SpreadMAPeriod), SlowMAPeriod) + ExtremeLookback + 10;
   if(rates_total < minBars) return(0);

   CleanupOldLabels();

   int start = rates_total - prev_calculated;
   if(prev_calculated > 0) start += 1;
   if(start > rates_total - 2) start = rates_total - 2;

   for(int i = start; i >= 1; i--)
   {
      NoDemandBuffer[i]       = EMPTY_VALUE;
      BuyingClimaxBuffer[i]   = EMPTY_VALUE;
      NoSupplyBuffer[i]       = EMPTY_VALUE;
      TestBuffer[i]           = EMPTY_VALUE;
      UpthrustBuffer[i]       = EMPTY_VALUE;
      StoppingVolumeBuffer[i] = EMPTY_VALUE;
      SellingClimaxBuffer[i]  = EMPTY_VALUE;

      double avgVol = AvgVolume(tick_volume, i, VolMAPeriod, rates_total);
      double avgSpr = AvgSpread(high, low, i, SpreadMAPeriod, rates_total);
      double atr    = GetATRValue(i);

      if(avgVol <= 0.0 || avgSpr <= 0.0 || atr <= 0.0) continue;
      double ignoredPrice;
      if(!IsNearLevel(i, high, low, rates_total, ignoredPrice)) continue;

      double barSpread = high[i] - low[i];

      bool downTrend    = IsDownTrend(i);
      bool upTrend      = IsUpTrend(i);
      bool isUpBar      = UpBar(close, i);
      bool isDownBar    = DownBar(close, i);
      bool narrowSpread = (barSpread < avgSpr * NarrowSpreadFactor);
      bool wideSpread   = (barSpread > avgSpr * WideSpreadFactor);
      bool lowVolume    = (tick_volume[i] < avgVol * LowVolumeFactor);
      bool veryLowVol   = (tick_volume[i] < avgVol * VeryLowVolumeFactor);
      bool highVolume   = (tick_volume[i] > avgVol * HighVolumeFactor);
      bool ultraHighVol = (tick_volume[i] > avgVol * UltraHighVolumeFactor);

      int signalShift = AlertOnCurrentBar ? 0 : 1;
      bool atHigh = IsLocalHighExtreme(high, i, rates_total, ExtremeLookback);
      bool atLow  = IsLocalLowExtreme(low, i, rates_total, ExtremeLookback);

      int topStack = 0;
      int lowStack = 0;

      bool noDemand = isUpBar && narrowSpread && lowVolume;
      if(UseTrendFilter) noDemand = noDemand && downTrend;
      bool ndConfirmed = (!UseConfirmation || ConfirmNoDemand(close, low, i));

      if(noDemand)
      {
         double arrowY = high[i] + atr * (ArrowOffsetATRFactor + topStack * ArrowStackStepATRFactor);
         double textY  = arrowY + GetTextGapPrice(atr, ndConfirmed) + atr * 0.3;

         NoDemandBuffer[i] = arrowY;
         DrawSignalText("LBL_ND", time[i], textY, ndConfirmed ? "ND+" : "ND", DodgerBlue, true);
         topStack++;

         if(i == signalShift && ndConfirmed)
            FireAlert("No Demand Confirmed", time[i], high[i], lastAlertTimeND);
      }

      bool buyingClimax = highVolume && wideSpread && atHigh;
      if(ClimaxOnlyAtExtremes) buyingClimax = buyingClimax && atHigh;

      if(buyingClimax)
      {
         double arrowY = high[i] + atr * (ArrowOffsetATRFactor + topStack * ArrowStackStepATRFactor);
         double textY  = arrowY + GetTextGapPrice(atr, false) + atr * 0.3;

         BuyingClimaxBuffer[i] = arrowY;
         DrawSignalText("LBL_BC", time[i], textY, "BC", Red, true);
         topStack++;

         if(i == signalShift)
            FireAlert("Buying Climax", time[i], high[i], lastAlertTimeBC);
      }

      bool noSupply = isDownBar && narrowSpread && lowVolume;
      if(UseTrendFilter) noSupply = noSupply && upTrend;
      bool nsConfirmed = (!UseConfirmation || ConfirmNoSupply(close, high, i));

      if(noSupply)
      {
         double arrowY = low[i] - atr * (ArrowOffsetATRFactor + lowStack * ArrowStackStepATRFactor);
         double textY  = arrowY - GetTextGapPrice(atr, nsConfirmed);

         NoSupplyBuffer[i] = arrowY;
         DrawSignalText("LBL_NS", time[i], textY, nsConfirmed ? "NS+" : "NS", LimeGreen, false);
         lowStack++;

         if(i == signalShift && nsConfirmed)
            FireAlert("No Supply Confirmed", time[i], low[i], lastAlertTimeNS);
      }

      bool testSignal = isDownBar && narrowSpread && veryLowVol && !IsWeakCloseNearLow(high[i], low[i], close[i]);
      if(UseTrendFilter) testSignal = testSignal && upTrend;
      bool testConfirmed = (!UseConfirmation || ConfirmTest(close, high, i));

      if(testSignal)
      {
         double arrowY = low[i] - atr * (ArrowOffsetATRFactor + lowStack * ArrowStackStepATRFactor);
         double textY  = arrowY - GetTextGapPrice(atr, testConfirmed);

         TestBuffer[i] = arrowY;
         DrawSignalText("LBL_TS", time[i], textY, testConfirmed ? "T+" : "T", DarkOrange, false);
         lowStack++;

         if(i == signalShift && testConfirmed)
            FireAlert("Test Confirmed", time[i], low[i], lastAlertTimeTS);
      }

      bool upthrust = wideSpread && highVolume && IsWeakCloseNearLow(high[i], low[i], close[i]) && (high[i] > high[i+1]);
      if(UseTrendFilter) upthrust = upthrust && downTrend;
      bool utConfirmed = (!UseConfirmation || ConfirmUpthrust(close, low, i));

      if(upthrust)
      {
         double arrowY = high[i] + atr * (ArrowOffsetATRFactor + topStack * ArrowStackStepATRFactor);
         double textY  = arrowY + GetTextGapPrice(atr, utConfirmed) + atr * 0.3;

         UpthrustBuffer[i] = arrowY;
         DrawSignalText("LBL_UT", time[i], textY, utConfirmed ? "UT+" : "UT", Crimson, true);
         topStack++;

         if(i == signalShift && utConfirmed)
            FireAlert("Upthrust Confirmed", time[i], high[i], lastAlertTimeUT);
      }

      bool stoppingVol = isDownBar && wideSpread && ultraHighVol && !IsWeakCloseNearLow(high[i], low[i], close[i]);
      if(UseTrendFilter)
      {
         double ma20Now = GetMAValue(FastMAPeriod, i);
         stoppingVol = stoppingVol && (close[i] < ma20Now || downTrend);
      }

      if(stoppingVol)
      {
         double arrowY = low[i] - atr * (ArrowOffsetATRFactor + lowStack * ArrowStackStepATRFactor);
         double textY  = arrowY - GetTextGapPrice(atr, false);

         StoppingVolumeBuffer[i] = arrowY;
         DrawSignalText("LBL_SV", time[i], textY, "SV", Magenta, false);
         lowStack++;

         if(i == signalShift)
            FireAlert("Stopping Volume", time[i], low[i], lastAlertTimeSV);
      }

      bool sellingClimax = highVolume && wideSpread && atLow;
      if(ClimaxOnlyAtExtremes) sellingClimax = sellingClimax && atLow;

      if(sellingClimax)
      {
         double arrowY = low[i] - atr * (ArrowOffsetATRFactor + lowStack * ArrowStackStepATRFactor);
         double textY  = arrowY - GetTextGapPrice(atr, false);

         SellingClimaxBuffer[i] = arrowY;
         DrawSignalText("LBL_SC", time[i], textY, "SC", DeepSkyBlue, false);
         lowStack++;

         if(i == signalShift)
            FireAlert("Selling Climax", time[i], low[i], lastAlertTimeSC);
      }
   }

   int s = 1;
   double levelPrice;
   bool nearLevelNow = IsNearLevel(s, high, low, rates_total, levelPrice);
   bool downTrendNow = IsDownTrend(s);
   bool upTrendNow   = IsUpTrend(s);
   bool confirmedNow = false;

   double avgSpreadNow = AvgSpread(high, low, s, SpreadMAPeriod, rates_total);
   double avgVolumeNow = AvgVolume(tick_volume, s, VolMAPeriod, rates_total);

   bool ndNow = (UpBar(close, s) &&
                 ((high[s]-low[s]) < avgSpreadNow * NarrowSpreadFactor) &&
                 (tick_volume[s] < avgVolumeNow * LowVolumeFactor));

   bool nsNow = (DownBar(close, s) &&
                 ((high[s]-low[s]) < avgSpreadNow * NarrowSpreadFactor) &&
                 (tick_volume[s] < avgVolumeNow * LowVolumeFactor));

   bool tsNow = (DownBar(close, s) &&
                 ((high[s]-low[s]) < avgSpreadNow * NarrowSpreadFactor) &&
                 (tick_volume[s] < avgVolumeNow * VeryLowVolumeFactor) &&
                 !IsWeakCloseNearLow(high[s], low[s], close[s]));

   bool utNow = (((high[s]-low[s]) > avgSpreadNow * WideSpreadFactor) &&
                 (tick_volume[s] > avgVolumeNow * HighVolumeFactor) &&
                 IsWeakCloseNearLow(high[s], low[s], close[s]) &&
                 (high[s] > high[s+1]));

   if(UseConfirmation)
      confirmedNow = ConfirmNoDemand(close, low, s) ||
                     ConfirmNoSupply(close, high, s) ||
                     ConfirmTest(close, high, s) ||
                     ConfirmUpthrust(close, low, s);
   else
      confirmedNow = ndNow || nsNow || tsNow || utNow;

   int score = CalcAPlusScore(s, nearLevelNow, downTrendNow, upTrendNow, confirmedNow, GetATRValue(s));
   double atr5d = CalcFilteredATR5D();

   string state = "Neutral";
   if(downTrendNow) state = "Bearish";
   if(upTrendNow)   state = "Bullish";

   DrawOrUpdatePanel(score, state, nearLevelNow, confirmedNow, atr5d, levelPrice);

   return(rates_total);
}
//+------------------------------------------------------------------+
