//+------------------------------------------------------------------+
//|              VSA_APlus_Final_MT4.mq4                             |
//|   VSA + MA20/50/200 + Key Levels + Alerts + Score + Labels       |
//+------------------------------------------------------------------+
#property strict
#property indicator_chart_window
#property indicator_buffers 7

#property indicator_color1 DodgerBlue   // No Demand
#property indicator_color2 Red          // Buying Climax
#property indicator_color3 LimeGreen    // No Supply
#property indicator_color4 Gold         // Test
#property indicator_color5 Crimson      // Upthrust
#property indicator_color6 Magenta      // Stopping Volume
#property indicator_color7 DeepSkyBlue  // Selling Climax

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
input int      VolMAPeriod              = 20;
input int      SpreadMAPeriod           = 20;

input double   LowVolumeFactor          = 0.70;
input double   VeryLowVolumeFactor      = 0.60;
input double   HighVolumeFactor         = 1.80;
input double   UltraHighVolumeFactor    = 2.20;

input double   NarrowSpreadFactor       = 0.75;
input double   WideSpreadFactor         = 1.35;

input int      FastMAPeriod             = 20;
input int      MidMAPeriod              = 50;
input int      SlowMAPeriod             = 200;
input int      MAMethod                 = MODE_SMA;
input int      MAPrice                  = PRICE_CLOSE;

input bool     UseTrendFilter           = true;
input bool     RequireMAAlignment       = false;

input bool     UseLevelFilter           = true;
input int      SwingLookback            = 3;
input int      LevelsToCheck            = 12;
input double   LevelDistanceATRFactor   = 0.35;

input int      ATRPeriod                = 14;
input double   ArrowOffsetATRFactor     = 0.18;

input bool     EnableAlerts             = true;
input bool     EnablePopupAlert         = true;
input bool     EnableSoundAlert         = true;
input string   SoundFileName            = "alert.wav";
input bool     AlertOnCurrentBar        = false;
input bool     OneAlertPerBar           = true;

input int      ExtremeLookback          = 7;
input bool     ClimaxOnlyAtExtremes     = true;

input bool     DrawTextLabels           = true;
input int      LabelFontSize            = 8;
input string   LabelFontName            = "Arial";
input bool     DeleteOldLabels          = true;
input int      MaxLabelBarsBack         = 300;

input bool     UseConfirmation          = true;
input bool     DrawScorePanel           = true;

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
void DrawLabel(string prefix, datetime t, double price, string text, color clr)
{
   if(!DrawTextLabels) return;

   string name = MakeObjName(prefix, t);
   if(ObjectFind(0, name) != -1) return;

   if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price))
      return;

   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, LabelFontName);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, LabelFontSize);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
}

//+------------------------------------------------------------------+
void CleanupOldLabels()
{
   if(!DeleteOldLabels) return;

   int secondsPerBar = PeriodSeconds();
   if(secondsPerBar <= 0) secondsPerBar = Period() * 60;

   datetime cutoff = TimeCurrent() - (secondsPerBar * MaxLabelBarsBack);

   for(int i = ObjectsTotal(0, 0, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i);
      if(StringFind(name, "LBL_") == 0)
      {
         datetime t = (datetime)ObjectGetInteger(0, name, OBJPROP_TIME);
         if(t < cutoff)
            ObjectDelete(0, name);
      }
   }
}

//+------------------------------------------------------------------+
void DrawPanelRow(int row, string text)
{
   if(!DrawScorePanel) return;

   string name = "VSA_APlus_Score_Panel" + IntegerToString(row);

   if(ObjectFind(0, name) == -1)
   {
      if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
         return;
   }

   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, 10);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, 20 + row * 20);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 10);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrWhite);
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   for(int row = 0; row < 4; row++)
      ObjectDelete(0, "VSA_APlus_Score_Panel" + IntegerToString(row));
}

int OnInit()
{
   ObjectDelete(0, "VSA_APlus_Score_Panel");
   IndicatorBuffers(7);

   SetIndexBuffer(0, NoDemandBuffer);
   SetIndexStyle(0, DRAW_ARROW);
   SetIndexArrow(0, 234);
   SetIndexLabel(0, "No Demand");

   SetIndexBuffer(1, BuyingClimaxBuffer);
   SetIndexStyle(1, DRAW_ARROW);
   SetIndexArrow(1, 159);
   SetIndexLabel(1, "Buying Climax");

   SetIndexBuffer(2, NoSupplyBuffer);
   SetIndexStyle(2, DRAW_ARROW);
   SetIndexArrow(2, 233);
   SetIndexLabel(2, "No Supply");

   SetIndexBuffer(3, TestBuffer);
   SetIndexStyle(3, DRAW_ARROW);
   SetIndexArrow(3, 108);
   SetIndexLabel(3, "Test");

   SetIndexBuffer(4, UpthrustBuffer);
   SetIndexStyle(4, DRAW_ARROW);
   SetIndexArrow(4, 234);
   SetIndexLabel(4, "Upthrust");

   SetIndexBuffer(5, StoppingVolumeBuffer);
   SetIndexStyle(5, DRAW_ARROW);
   SetIndexArrow(5, 159);
   SetIndexLabel(5, "Stopping Volume");

   SetIndexBuffer(6, SellingClimaxBuffer);
   SetIndexStyle(6, DRAW_ARROW);
   SetIndexArrow(6, 159);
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
double AvgVolume(const long &tick_volume[], int shift, int period, int bars)
{
   if(shift + period >= bars) return(0);

   double sum = 0;
   int count = 0;

   for(int i = shift + 1; i <= shift + period; i++)
   {
      sum += tick_volume[i];
      count++;
   }

   if(count == 0) return(0);
   return(sum / count);
}

//+------------------------------------------------------------------+
double AvgSpread(const double &high[], const double &low[], int shift, int period, int bars)
{
   if(shift + period >= bars) return(0);

   double sum = 0;
   int count = 0;

   for(int i = shift + 1; i <= shift + period; i++)
   {
      sum += (high[i] - low[i]);
      count++;
   }

   if(count == 0) return(0);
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
bool IsNearLevel(int shift, const double &high[], const double &low[], int bars, double &matchedPrice)
{
   matchedPrice = 0.0;
   if(!UseLevelFilter) return(true);

   double atr = GetATRValue(shift);
   if(atr <= 0) return(false);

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
         if(MathAbs(priceMid - high[i]) <= tolerance)
         {
            matchedPrice = high[i];
            return(true);
         }
         found++;
      }

      if(isSwingLow)
      {
         if(MathAbs(priceMid - low[i]) <= tolerance)
         {
            matchedPrice = low[i];
            return(true);
         }
         found++;
      }

      if(found >= LevelsToCheck) break;
   }

   return(false);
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
   double spread = highPrice - lowPrice;
   if(spread <= 0) return(false);

   double closePos = (closePrice - lowPrice) / spread;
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
   
   Print(TimeToString(barTime, TIME_SECONDS), " | ", Symbol(), " ", TFToStr(Period()), " | ", signalName, " | ", DoubleToString(price, Digits));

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

   if(atr > 0) score += 15;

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

      if(avgVol <= 0 || avgSpr <= 0 || atr <= 0) continue;

      double ignoredLevel;
      bool nearLevel = IsNearLevel(i, high, low, rates_total, ignoredLevel);
      if(!nearLevel) continue;

      double barSpread = high[i] - low[i];
      double offset    = atr * ArrowOffsetATRFactor;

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

      // 1) No Demand
      bool noDemand = isUpBar && narrowSpread && lowVolume;
      if(UseTrendFilter) noDemand = noDemand && downTrend;
      bool ndConfirmed = (!UseConfirmation || ConfirmNoDemand(close, low, i));

      if(noDemand)
      {
         double y = high[i] + offset;
         NoDemandBuffer[i] = y;
         DrawLabel("LBL_ND", time[i], y + offset * 0.35, ndConfirmed ? "ND+" : "ND", DodgerBlue);
         if(i == signalShift && ndConfirmed)
            FireAlert("No Demand Confirmed", time[i], high[i], lastAlertTimeND);
      }

      // 2) Buying Climax
      bool buyingClimax = highVolume && wideSpread && atHigh;
      if(ClimaxOnlyAtExtremes) buyingClimax = buyingClimax && atHigh;

      if(buyingClimax)
      {
         double y = high[i] + offset * 1.2;
         BuyingClimaxBuffer[i] = y;
         DrawLabel("LBL_BC", time[i], y + offset * 0.35, "BC", Red);
         if(i == signalShift)
            FireAlert("Buying Climax", time[i], high[i], lastAlertTimeBC);
      }

      // 3) No Supply
      bool noSupply = isDownBar && narrowSpread && lowVolume;
      if(UseTrendFilter) noSupply = noSupply && upTrend;
      bool nsConfirmed = (!UseConfirmation || ConfirmNoSupply(close, high, i));

      if(noSupply)
      {
         double y = low[i] - offset;
         NoSupplyBuffer[i] = y;
         DrawLabel("LBL_NS", time[i], y - offset * 0.35, nsConfirmed ? "NS+" : "NS", LimeGreen);
         if(i == signalShift && nsConfirmed)
            FireAlert("No Supply Confirmed", time[i], low[i], lastAlertTimeNS);
      }

      // 4) Test
      bool testSignal = isDownBar && narrowSpread && veryLowVol && !IsWeakCloseNearLow(high[i], low[i], close[i]);
      if(UseTrendFilter) testSignal = testSignal && upTrend;
      bool testConfirmed = (!UseConfirmation || ConfirmTest(close, high, i));

      if(testSignal)
      {
         double y = low[i] - offset * 1.3;
         TestBuffer[i] = y;
         DrawLabel("LBL_TS", time[i], y - offset * 0.35, testConfirmed ? "Test+" : "Test", Gold);
         if(i == signalShift && testConfirmed)
            FireAlert("Test Confirmed", time[i], low[i], lastAlertTimeTS);
      }

      // 5) Upthrust
      bool upthrust = wideSpread && highVolume && IsWeakCloseNearLow(high[i], low[i], close[i]) && (high[i] > high[i+1]);
      if(UseTrendFilter) upthrust = upthrust && downTrend;
      bool utConfirmed = (!UseConfirmation || ConfirmUpthrust(close, low, i));

      if(upthrust)
      {
         double y = high[i] + offset * 1.4;
         UpthrustBuffer[i] = y;
         DrawLabel("LBL_UT", time[i], y + offset * 0.35, utConfirmed ? "UT+" : "UT", Crimson);
         if(i == signalShift && utConfirmed)
            FireAlert("Upthrust Confirmed", time[i], high[i], lastAlertTimeUT);
      }

      // 6) Stopping Volume
      bool stoppingVol = isDownBar && wideSpread && ultraHighVol && !IsWeakCloseNearLow(high[i], low[i], close[i]);
      if(UseTrendFilter)
      {
         double ma20 = GetMAValue(FastMAPeriod, i);
         stoppingVol = stoppingVol && (close[i] < ma20 || downTrend);
      }

      if(stoppingVol)
      {
         double y = low[i] - offset * 1.6;
         StoppingVolumeBuffer[i] = y;
         DrawLabel("LBL_SV", time[i], y - offset * 0.35, "SV", Magenta);
         if(i == signalShift)
            FireAlert("Stopping Volume", time[i], low[i], lastAlertTimeSV);
      }

      // 7) Selling Climax
      bool sellingClimax = highVolume && wideSpread && atLow;
      if(ClimaxOnlyAtExtremes) sellingClimax = sellingClimax && atLow;

      if(sellingClimax)
      {
         double y = low[i] - offset * 1.2;
         SellingClimaxBuffer[i] = y;
         DrawLabel("LBL_SC", time[i], y - offset * 0.35, "SC", DeepSkyBlue);
         if(i == signalShift)
            FireAlert("Selling Climax", time[i], low[i], lastAlertTimeSC);
      }
   }

   // Score panel for last closed bar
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

   string state = "Neutral";
   if(downTrendNow) state = "Bearish";
   if(upTrendNow)   state = "Bullish";

   string levelText = "No";
   if(!UseLevelFilter) levelText = "Off";
   else if(nearLevelNow) levelText = "Yes, " + DoubleToString(levelPrice, _Digits);

   DrawPanelRow(0, "VSA A+ Score: " + IntegerToString(score) + "/100");
   DrawPanelRow(1, "Trend: " + state);
   DrawPanelRow(2, "Level: " + levelText);
   DrawPanelRow(3, "Confirmed: " + (confirmedNow ? "Yes" : "No"));

   return(rates_total);
}
//+------------------------------------------------------------------+
