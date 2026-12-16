#property strict

// ============================================================
// K_TradePanel
// MT4 Expert Advisor panel (calculation panel, no trading yet)
// Compact UI, collapsed by default
// Editable fields: Level, Entry, Risk
// Dir switch: BUY / SELL
// Stop % switch: 10 / 15 / 20
// Buffer moved to MAIN
// ============================================================

// -------------------------
// Inputs
// -------------------------
input double InpRiskMoney       = 10.0;
input bool   InpIsBuy           = true;
input double InpStrongLevel     = 0.92200;
input double InpRR              = 3.0;

input int    InpBaseStopPercent = 15;      // 10 / 15 / 20
input bool   InpAllowManualATR5 = true;
input double InpManualATR5      = 0.0;

input int    InpCorner          = 0;       // 0 LU, 1 RU, 2 LL, 3 RL
input int    InpX               = 12;
input int    InpY               = 18;
input int    InpUpdateMs        = 500;

// -------------------------
// Constants
// -------------------------
#define TAB_MAIN 0
#define TAB_DIAG 1

string PREFIX = "KTP_";

// -------------------------
// UI State
// -------------------------
int   g_activeTab  = TAB_MAIN;
bool  g_collapsed  = true;
ulong g_lastUiTick = 0;

// -------------------------
// Runtime editable values
// -------------------------
double g_userRiskMoney       = 0.0;
double g_userStrongLevel     = 0.0;
bool   g_userIsBuy           = true;
int    g_userBaseStopPercent = 15;

bool   g_manualEntryEnabled  = false;
double g_manualEntryValue    = 0.0;

// -------------------------
// Model
// -------------------------
double g_ATR5           = 0.0;
double g_ATR5_pts       = 0.0;
double g_BaseStop       = 0.0;
double g_Buffer         = 0.0;
double g_Entry          = 0.0;
double g_SL             = 0.0;
double g_TP             = 0.0;
double g_RiskDistance   = 0.0;
double g_StopPoints     = 0.0;
double g_PointValue     = 0.0;
double g_LossPerLot     = 0.0;
double g_LotRaw         = 0.0;
double g_LotFinal       = 0.0;

int    g_validBars      = 0;
string g_status         = "OK";

double g_StopLevelPts   = 0.0;
double g_FreezeLevelPts = 0.0;

// ============================================================
// Utility
// ============================================================
double ClampD(double v, double vmin, double vmax)
{
   if(v < vmin) return vmin;
   if(v > vmax) return vmax;
   return v;
}

string DirText(bool isBuy)
{
   return isBuy ? "BUY" : "SELL";
}

int LotDigitsByStep(double lotStep)
{
   if(lotStep >= 1.0)   return 0;
   if(lotStep >= 0.1)   return 1;
   if(lotStep >= 0.01)  return 2;
   if(lotStep >= 0.001) return 3;
   return 4;
}

double RoundToTick(double value)
{
   double tickSize = MarketInfo(Symbol(), MODE_TICKSIZE);
   if(tickSize <= 0.0) return NormalizeDouble(value, Digits);
   return NormalizeDouble(MathRound(value / tickSize) * tickSize, Digits);
}

double FloorToLotStep(double lot)
{
   double step = MarketInfo(Symbol(), MODE_LOTSTEP);
   if(step <= 0.0) return lot;

   double result = MathFloor(lot / step + 1e-10) * step;
   return NormalizeDouble(result, LotDigitsByStep(step));
}

string FmtPrice(double v) { return DoubleToString(v, Digits); }
string Fmt1(double v)     { return DoubleToString(v, 1); }
string Fmt2(double v)     { return DoubleToString(v, 2); }
string Fmt5(double v)     { return DoubleToString(v, 5); }

bool StartsWith(string s, string prefix)
{
   return StringFind(s, prefix, 0) == 0;
}

double ParseDoubleSafe(string s, double fallbackValue)
{
   s = StringTrimLeft(StringTrimRight(s));
   if(s == "") return fallbackValue;
   return StrToDouble(s);
}

void DeletePanelObjects()
{
   int total = ObjectsTotal();
   for(int i = total - 1; i >= 0; i--)
   {
      string name = ObjectName(i);
      if(StartsWith(name, PREFIX))
         ObjectDelete(name);
   }
}

// ============================================================
// UI objects
// ============================================================
bool CreateRect(string name, int x, int y, int w, int h, color bg, color border)
{
   if(!ObjectCreate(name, OBJ_RECTANGLE_LABEL, 0, 0, 0))
      return false;

   ObjectSet(name, OBJPROP_CORNER, InpCorner);
   ObjectSet(name, OBJPROP_XDISTANCE, x);
   ObjectSet(name, OBJPROP_YDISTANCE, y);
   ObjectSet(name, OBJPROP_XSIZE, w);
   ObjectSet(name, OBJPROP_YSIZE, h);
   ObjectSet(name, OBJPROP_BACK, false);
   ObjectSet(name, OBJPROP_SELECTABLE, false);
   ObjectSet(name, OBJPROP_HIDDEN, true);

   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, border);
   ObjectSetInteger(0, name, OBJPROP_COLOR, border);

   return true;
}

bool CreateButton(string name, string text, int x, int y, int w, int h, color bg, color fg)
{
   if(!ObjectCreate(name, OBJ_BUTTON, 0, 0, 0))
      return false;

   ObjectSet(name, OBJPROP_CORNER, InpCorner);
   ObjectSet(name, OBJPROP_XDISTANCE, x);
   ObjectSet(name, OBJPROP_YDISTANCE, y);
   ObjectSet(name, OBJPROP_XSIZE, w);
   ObjectSet(name, OBJPROP_YSIZE, h);
   ObjectSet(name, OBJPROP_SELECTABLE, false);
   ObjectSet(name, OBJPROP_HIDDEN, true);

   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, clrSilver);
   ObjectSetInteger(0, name, OBJPROP_COLOR, fg);
   ObjectSetString(0, name, OBJPROP_TEXT, text);

   return true;
}

bool CreateLabel(string name, string text, int x, int y, color fg, int fontSize)
{
   if(!ObjectCreate(name, OBJ_LABEL, 0, 0, 0))
      return false;

   ObjectSet(name, OBJPROP_CORNER, InpCorner);
   ObjectSet(name, OBJPROP_XDISTANCE, x);
   ObjectSet(name, OBJPROP_YDISTANCE, y);
   ObjectSet(name, OBJPROP_SELECTABLE, false);
   ObjectSet(name, OBJPROP_HIDDEN, true);

   ObjectSetText(name, text, fontSize, "Consolas", fg);
   return true;
}

bool CreateEdit(string name, string text, int x, int y, int w, int h)
{
   if(!ObjectCreate(name, OBJ_EDIT, 0, 0, 0))
      return false;

   ObjectSetInteger(0, name, OBJPROP_CORNER, InpCorner);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);

   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, clrBlack);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, clrDimGray);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);

   // Important for proper edit behavior
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_READONLY, false);

   ObjectSetString(0, name, OBJPROP_TEXT, text);
   return true;
}

// ============================================================
// Symbol params
// ============================================================
void RefreshBrokerLevels()
{
   g_StopLevelPts   = MarketInfo(Symbol(), MODE_STOPLEVEL);
   g_FreezeLevelPts = MarketInfo(Symbol(), MODE_FREEZELEVEL);
}

// ============================================================
// ATR5
// ============================================================
double GetAtrAvg(int maxShift)
{
   double sumATR = 0.0;
   int count = 0;

   for(int shift = 1; shift <= maxShift; shift++)
   {
      double atr = iATR(Symbol(), PERIOD_D1, 14, shift);
      if(atr > 0.0)
      {
         sumATR += atr;
         count++;
      }
   }

   if(count <= 0) return 0.0;
   return sumATR / count;
}

bool ComputeATR5(double &atr5, double &atr5Pts, int &validBars, string &statusText)
{
   atr5 = 0.0;
   atr5Pts = 0.0;
   validBars = 0;
   statusText = "OK";

   double point = MarketInfo(Symbol(), MODE_POINT);
   if(point <= 0.0)
   {
      statusText = "Calculation error: Point=0";
      return false;
   }

   int depths[2];
   depths[0] = 20;
   depths[1] = 30;

   for(int pass = 0; pass < 2; pass++)
   {
      int scanDepth = depths[pass];
      double atrAvg = GetAtrAvg(scanDepth);

      if(atrAvg <= 0.0)
      {
         statusText = "Calculation error: ATR_avg=0";
         return false;
      }

      double sumRange = 0.0;
      validBars = 0;

      for(int shift = 1; shift <= scanDepth; shift++)
      {
         double high  = iHigh(Symbol(), PERIOD_D1, shift);
         double low   = iLow(Symbol(), PERIOD_D1, shift);
         double range = high - low;
         double atr   = iATR(Symbol(), PERIOD_D1, 14, shift);

         if(range <= 0.0) continue;
         if(atr <= 0.0) continue;

         bool invalidLarge = (atr >= 2.0 * atrAvg);
         bool invalidSmall = (atr <= atrAvg / 3.0);

         if(invalidLarge || invalidSmall)
            continue;

         sumRange += range;
         validBars++;

         if(validBars >= 5)
         {
            atr5 = sumRange / 5.0;
            atr5Pts = atr5 / point;
            statusText = "OK";
            return true;
         }
      }
   }

   if(InpAllowManualATR5 && InpManualATR5 > 0.0)
   {
      atr5 = InpManualATR5;
      atr5Pts = atr5 / point;
      validBars = 0;
      statusText = "OK (manual ATR5)";
      return true;
   }

   atr5 = 0.0;
   atr5Pts = 0.0;
   statusText = "Not enough valid D1 bars";
   return false;
}

// ============================================================
// Calculations
// ============================================================
double GetBaseStopPercent()
{
   if(g_userBaseStopPercent == 10) return 0.10;
   if(g_userBaseStopPercent == 15) return 0.15;
   if(g_userBaseStopPercent == 20) return 0.20;
   return 0.15;
}

bool CalculatePanelModel()
{
   g_status = "OK";

   double point     = MarketInfo(Symbol(), MODE_POINT);
   double tickValue = MarketInfo(Symbol(), MODE_TICKVALUE);
   double tickSize  = MarketInfo(Symbol(), MODE_TICKSIZE);
   double minLot    = MarketInfo(Symbol(), MODE_MINLOT);
   double maxLot    = MarketInfo(Symbol(), MODE_MAXLOT);

   if(point <= 0.0)           { g_status = "Point=0"; return false; }
   if(tickValue <= 0.0)       { g_status = "TickValue=0"; return false; }
   if(tickSize <= 0.0)        { g_status = "TickSize=0"; return false; }
   if(g_userRiskMoney <= 0.0) { g_status = "Risk<=0"; return false; }

   RefreshBrokerLevels();

   bool atrOk = ComputeATR5(g_ATR5, g_ATR5_pts, g_validBars, g_status);
   if(!atrOk && g_ATR5 <= 0.0)
      return false;

   g_BaseStop = RoundToTick(g_ATR5 * GetBaseStopPercent());
   if(g_BaseStop <= 0.0)
   {
      g_status = "BaseStop<=0";
      return false;
   }

   g_Buffer = RoundToTick(g_BaseStop * 0.2);
   if(g_Buffer <= 0.0)
   {
      g_status = "Buffer<=0";
      return false;
   }

   if(g_manualEntryEnabled && g_manualEntryValue > 0.0)
      g_Entry = NormalizeDouble(g_manualEntryValue, Digits);
   else
   {
      if(g_userIsBuy)
         g_Entry = NormalizeDouble(g_userStrongLevel + g_Buffer, Digits);
      else
         g_Entry = NormalizeDouble(g_userStrongLevel - g_Buffer, Digits);
   }

   if(g_userIsBuy)
      g_SL = NormalizeDouble(g_Entry - g_BaseStop, Digits);
   else
      g_SL = NormalizeDouble(g_Entry + g_BaseStop, Digits);

   if(g_userIsBuy && g_SL >= g_Entry)
   {
      g_status = "BUY: SL>=Entry";
      return false;
   }
   if(!g_userIsBuy && g_SL <= g_Entry)
   {
      g_status = "SELL: SL<=Entry";
      return false;
   }

   g_RiskDistance = MathAbs(g_Entry - g_SL);
   if(g_RiskDistance <= 0.0)
   {
      g_status = "RiskDist<=0";
      return false;
   }

   if(g_userIsBuy)
      g_TP = NormalizeDouble(g_Entry + g_RiskDistance * InpRR, Digits);
   else
      g_TP = NormalizeDouble(g_Entry - g_RiskDistance * InpRR, Digits);

   g_StopPoints = g_RiskDistance / point;
   g_PointValue = tickValue * point / tickSize;
   g_LossPerLot = g_StopPoints * g_PointValue;

   if(g_LossPerLot <= 0.0)
   {
      g_status = "Loss/lot<=0";
      return false;
   }

   g_LotRaw   = g_userRiskMoney / g_LossPerLot;
   g_LotFinal = FloorToLotStep(g_LotRaw);
   g_LotFinal = ClampD(g_LotFinal, minLot, maxLot);

   g_status = "OK";
   return true;
}

// ============================================================
// UI Draw
// ============================================================
void DrawDiagRow(string id, string left, string right, int x, int y, color clrLeft, color clrRight)
{
   CreateLabel(PREFIX + id + "_L", left, x, y, clrLeft, 8);
   CreateLabel(PREFIX + id + "_R", right, x + 98, y, clrRight, 8);
}

void DrawMainTab(int x, int y, int w)
{
   int lh = 19;

   // Dir
   CreateLabel(PREFIX + "lbl_dir", "Dir", x, y + 2, clrSilver, 8);
   CreateButton(PREFIX + "btn_dir", DirText(g_userIsBuy), x + 96, y, 68, 16,
                g_userIsBuy ? clrDarkGreen : clrMaroon, clrWhite);

   // Level
   CreateLabel(PREFIX + "lbl_level", "Level", x, y + lh * 1 + 2, clrSilver, 8);
   CreateEdit(PREFIX + "edit_level", FmtPrice(g_userStrongLevel), x + 96, y + lh * 1, 82, 16);

   // Entry
   CreateLabel(PREFIX + "lbl_entry", "Entry", x, y + lh * 2 + 2, clrSilver, 8);
   CreateEdit(PREFIX + "edit_entry", FmtPrice(g_manualEntryEnabled ? g_manualEntryValue : g_Entry), x + 96, y + lh * 2, 62, 16);
   CreateButton(PREFIX + "btn_entry_mode", g_manualEntryEnabled ? "M" : "A",
                x + 162, y + lh * 2, 16, 16,
                g_manualEntryEnabled ? clrMaroon : clrDarkGreen, clrWhite);

   // Risk
   CreateLabel(PREFIX + "lbl_risk", "Risk", x, y + lh * 3 + 2, clrSilver, 8);
   CreateEdit(PREFIX + "edit_risk", Fmt2(g_userRiskMoney), x + 96, y + lh * 3, 82, 16);

   // Stop %
   CreateLabel(PREFIX + "lbl_stop", "Stop %", x, y + lh * 4 + 2, clrSilver, 8);

   color c10 = (g_userBaseStopPercent == 10 ? clrDarkGreen : clrDarkSlateGray);
   color c15 = (g_userBaseStopPercent == 15 ? clrDarkGreen : clrDarkSlateGray);
   color c20 = (g_userBaseStopPercent == 20 ? clrDarkGreen : clrDarkSlateGray);

   CreateButton(PREFIX + "btn_stop10", "10", x + 96,  y + lh * 4, 24, 16, c10, clrWhite);
   CreateButton(PREFIX + "btn_stop15", "15", x + 124, y + lh * 4, 24, 16, c15, clrWhite);
   CreateButton(PREFIX + "btn_stop20", "20", x + 152, y + lh * 4, 24, 16, c20, clrWhite);

   // Buffer moved to MAIN
   CreateLabel(PREFIX + "out_buf_l", "Buffer", x, y + lh * 5 + 2, clrSilver, 8);
   CreateLabel(PREFIX + "out_buf_r", FmtPrice(g_Buffer), x + 96, y + lh * 5 + 2, clrWhite, 8);

   // SL
   CreateLabel(PREFIX + "out_sl_l", "SL", x, y + lh * 6 + 2, clrSilver, 8);
   CreateLabel(PREFIX + "out_sl_r", FmtPrice(g_SL), x + 96, y + lh * 6 + 2, clrTomato, 8);

   // TP
   CreateLabel(PREFIX + "out_tp_l", "TP", x, y + lh * 7 + 2, clrSilver, 8);
   CreateLabel(PREFIX + "out_tp_r", FmtPrice(g_TP), x + 96, y + lh * 7 + 2, clrAqua, 8);

   // Lot
   CreateLabel(PREFIX + "out_lot_l", "Lot", x, y + lh * 8 + 2, clrSilver, 8);
   CreateLabel(PREFIX + "out_lot_r", Fmt2(g_LotFinal), x + 96, y + lh * 8 + 2, clrGold, 8);

   // Status
   CreateLabel(PREFIX + "out_st_l", "Status", x, y + lh * 9 + 2, clrSilver, 8);
   CreateLabel(PREFIX + "out_st_r", g_status, x + 96, y + lh * 9 + 2,
               (StringFind(g_status, "OK", 0) == 0 ? clrLime : clrOrange), 8);
}

void DrawDiagTab(int x, int y)
{
   int lh = 13;

   DrawDiagRow("d1",  "ATR5",      FmtPrice(g_ATR5),             x, y + lh * 0,  clrSilver, clrWhite);
   DrawDiagRow("d2",  "ATR5pts",   Fmt1(g_ATR5_pts),             x, y + lh * 1,  clrSilver, clrWhite);
   DrawDiagRow("d3",  "BaseStop",  FmtPrice(g_BaseStop),         x, y + lh * 2,  clrSilver, clrWhite);
   DrawDiagRow("d4",  "RiskDist",  FmtPrice(g_RiskDistance),     x, y + lh * 3,  clrSilver, clrWhite);
   DrawDiagRow("d5",  "StopPts",   Fmt1(g_StopPoints),           x, y + lh * 4,  clrSilver, clrWhite);
   DrawDiagRow("d6",  "PointVal",  Fmt5(g_PointValue),           x, y + lh * 5,  clrSilver, clrWhite);
   DrawDiagRow("d7",  "Loss/lot",  Fmt2(g_LossPerLot),           x, y + lh * 6,  clrSilver, clrWhite);
   DrawDiagRow("d8",  "RawLot",    Fmt2(g_LotRaw),               x, y + lh * 7,  clrSilver, clrWhite);
   DrawDiagRow("d9",  "FinalLot",  Fmt2(g_LotFinal),             x, y + lh * 8,  clrSilver, clrGold);
   DrawDiagRow("d10", "RR",        Fmt2(InpRR),                  x, y + lh * 9,  clrSilver, clrWhite);
   DrawDiagRow("d11", "D1 valid",  IntegerToString(g_validBars), x, y + lh * 10, clrSilver, clrWhite);
   DrawDiagRow("d12", "StopLvl",   Fmt1(g_StopLevelPts),         x, y + lh * 11, clrSilver, clrWhite);
   DrawDiagRow("d13", "FreezeLvl", Fmt1(g_FreezeLevelPts),       x, y + lh * 12, clrSilver, clrWhite);
   DrawDiagRow("d14", "Status",    g_status,                     x, y + lh * 13, clrSilver,
               (StringFind(g_status, "OK", 0) == 0 ? clrLime : clrOrange));
}

void DrawCollapsed(int x, int y, int w)
{
   CreateRect(PREFIX + "bg", x, y, w, 34, clrBlack, clrDimGray);
   CreateLabel(PREFIX + "title", "K TradePanel", x + 8, y + 6, clrWhite, 9);

   CreateLabel(PREFIX + "mini1", "L:" + Fmt2(g_LotFinal), x + 92, y + 6, clrGold, 8);
   CreateLabel(PREFIX + "mini2", "R:" + Fmt2(g_userRiskMoney), x + 138, y + 6, clrAqua, 8);
   CreateLabel(PREFIX + "mini3", DirText(g_userIsBuy), x + 192, y + 6, g_userIsBuy ? clrLime : clrTomato, 8);

   CreateButton(PREFIX + "btn_expand", "+", x + w - 24, y + 5, 18, 18, clrDarkSlateGray, clrWhite);
}

void DrawExpanded(int x, int y, int w, int h)
{
   CreateRect(PREFIX + "bg", x, y, w, h, clrBlack, clrDimGray);

   CreateLabel(PREFIX + "title", "K TradePanel", x + 8, y + 6, clrWhite, 9);

   color mainBg = (g_activeTab == TAB_MAIN ? clrDarkGreen : clrDarkSlateGray);
   color diagBg = (g_activeTab == TAB_DIAG ? clrDarkBlue  : clrDarkSlateGray);

   CreateButton(PREFIX + "btn_main", "MAIN", x + 8,  y + 22, 42, 18, mainBg, clrWhite);
   CreateButton(PREFIX + "btn_diag", "DIAG", x + 54, y + 22, 42, 18, diagBg, clrWhite);
   CreateButton(PREFIX + "btn_col",  "-",    x + w - 24, y + 5, 18, 18, clrMaroon, clrWhite);

   int contentX = x + 8;
   int contentY = y + 48;

   if(g_activeTab == TAB_MAIN)
      DrawMainTab(contentX, contentY, w - 16);
   else
      DrawDiagTab(contentX, contentY);
}

void DrawPanel()
{
   DeletePanelObjects();

   int panelW = 238;
   int panelH = (g_activeTab == TAB_MAIN ? 252 : 232);

   if(g_collapsed)
   {
      DrawCollapsed(InpX, InpY, panelW);
      return;
   }

   DrawExpanded(InpX, InpY, panelW, panelH);
}

// ============================================================
// Sync from edit boxes
// ============================================================
void SyncEditField(string objName)
{
   string text = ObjectGetString(0, objName, OBJPROP_TEXT);

   if(objName == PREFIX + "edit_level")
   {
      g_userStrongLevel = ParseDoubleSafe(text, g_userStrongLevel);
   }
   else if(objName == PREFIX + "edit_risk")
   {
      g_userRiskMoney = ParseDoubleSafe(text, g_userRiskMoney);
   }
   else if(objName == PREFIX + "edit_entry")
   {
      double v = ParseDoubleSafe(text, g_manualEntryEnabled ? g_manualEntryValue : g_Entry);
      g_manualEntryValue = v;
   }
}

void SyncAllMainEdits()
{
   if(ObjectFind(PREFIX + "edit_level") >= 0) SyncEditField(PREFIX + "edit_level");
   if(ObjectFind(PREFIX + "edit_risk")  >= 0) SyncEditField(PREFIX + "edit_risk");
   if(ObjectFind(PREFIX + "edit_entry") >= 0) SyncEditField(PREFIX + "edit_entry");
}

// ============================================================
// Update
// ============================================================
bool NeedRefreshUI()
{
   ulong nowMs = GetTickCount();
   if(nowMs - g_lastUiTick >= (ulong)InpUpdateMs)
   {
      g_lastUiTick = nowMs;
      return true;
   }
   return false;
}

void RecalculateAndRedraw(bool force)
{
   if(force || NeedRefreshUI())
   {
      CalculatePanelModel();
      DrawPanel();
   }
}

// ============================================================
// MT4 events
// ============================================================
int init()
{
   g_userRiskMoney       = InpRiskMoney;
   g_userStrongLevel     = InpStrongLevel;
   g_userIsBuy           = InpIsBuy;
   g_userBaseStopPercent = InpBaseStopPercent;

   if(g_userBaseStopPercent != 10 && g_userBaseStopPercent != 15 && g_userBaseStopPercent != 20)
      g_userBaseStopPercent = 15;

   g_manualEntryEnabled = false;
   g_manualEntryValue   = 0.0;

   RefreshBrokerLevels();
   CalculatePanelModel();
   DrawPanel();
   return(0);
}

int deinit()
{
   DeletePanelObjects();
   return(0);
}

int start()
{
   // Avoid constant redraw in MAIN while editing
   if(g_collapsed || g_activeTab == TAB_DIAG)
      RecalculateAndRedraw(false);
   else
      CalculatePanelModel();

   return(0);
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      if(sparam == PREFIX + "btn_main")
      {
         SyncAllMainEdits();
         g_activeTab = TAB_MAIN;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_diag")
      {
         SyncAllMainEdits();
         g_activeTab = TAB_DIAG;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_col")
      {
         SyncAllMainEdits();
         g_collapsed = true;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_expand")
      {
         g_collapsed = false;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_dir")
      {
         SyncAllMainEdits();
         g_userIsBuy = !g_userIsBuy;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_stop10")
      {
         SyncAllMainEdits();
         g_userBaseStopPercent = 10;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_stop15")
      {
         SyncAllMainEdits();
         g_userBaseStopPercent = 15;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_stop20")
      {
         SyncAllMainEdits();
         g_userBaseStopPercent = 20;
         RecalculateAndRedraw(true);
      }
      else if(sparam == PREFIX + "btn_entry_mode")
      {
         SyncAllMainEdits();
         g_manualEntryEnabled = !g_manualEntryEnabled;

         if(!g_manualEntryEnabled)
            g_manualEntryValue = 0.0;
         else
            g_manualEntryValue = g_Entry;

         RecalculateAndRedraw(true);
      }
   }
   else if(id == CHARTEVENT_OBJECT_ENDEDIT)
   {
      SyncEditField(sparam);
      RecalculateAndRedraw(true);
   }
}