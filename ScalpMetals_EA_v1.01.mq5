//+------------------------------------------------------------------+
//|                                        ScalpMetals_EA_v1.01.mq5   |
//|  EA de scalping para metales (XAUUSD / XAGUSD) en MetaTrader 5   |
//|                                                                    |
//|  ESTRATEGIA: Reversión a la media con Bandas de Bollinger,        |
//|  confirmada por RSI en extremo y filtro de volatilidad (ATR),     |
//|  operando únicamente dentro de ventanas horarias configurables    |
//|  (sesiones de Londres/NY), con filtro de spread, filtro de        |
//|  rollover/fin de semana y filtro de noticias de alto impacto.     |
//|                                                                    |
//|  ARQUITECTURA MODULAR:                                            |
//|    1) MÓDULO DE FILTROS DE MERCADO (horario, spread, volatilidad, |
//|       noticias, estado del mercado)                               |
//|    2) MÓDULO DE SEÑAL (entrada/salida)                            |
//|    3) MÓDULO DE GESTIÓN DE RIESGO (sizing, SL/TP, drawdown)       |
//|    4) MÓDULO DE EJECUCIÓN (envío/gestión de órdenes)              |
//|    5) MÓDULO DE REGISTRO (CSV por operación, heartbeat, E0)       |
//|                                                                    |
//|  CAMBIOS v1.01 respecto a v1.00 (ver LEEME.md y BITACORA.md):     |
//|    - La gestión de posiciones (break-even / trailing) se dispara  |
//|      por cierre de vela y por nivel, NUNCA por tick. Se cuenta    |
//|      el número de ORDER_MODIFY por día y se registra en el CSV.   |
//|    - Registro CSV por operación (apertura, cierre, modificación,  |
//|      candados, heartbeat, cierre de día), un archivo por corrida  |
//|      en carpeta por versión.                                      |
//|    - Heartbeat por temporizador con alerta por margen bajo y por  |
//|      posición estancada.                                          |
//|    - Validación de SYMBOL_TRADE_STOPS_LEVEL y FREEZE_LEVEL antes  |
//|      de enviar o modificar una orden.                             |
//|    - Input de rearme explícito del candado global y de la pausa   |
//|      por cierre externo.                                          |
//|    - Pausa persistente cuando una posición del EA se cierra desde |
//|      fuera (cliente/móvil/web): cierre externo = pausa.           |
//|    - El control de nueva vela se evalúa ANTES de los filtros de   |
//|      entrada: la señal sólo se evalúa en el primer tick de vela.  |
//|    - Diagnóstico E0 del símbolo y la cuenta en el log al iniciar. |
//|                                                                    |
//|  AVISO: Este código es una herramienta de trading algorítmico,    |
//|  no constituye asesoría financiera. El trading apalancado de      |
//|  metales conlleva riesgo real de pérdida de capital. Los          |
//|  resultados de backtesting NO garantizan resultados futuros.      |
//|  Debe validarse exhaustivamente en demo antes de usar en real.    |
//+------------------------------------------------------------------+
#property copyright "Generado como asistencia técnica - no es asesoría financiera"
#property version   "1.01"
#property strict

#include <Trade\Trade.mqh>

#define EA_VERSION "1.01"
#define EA_NAME    "ScalpMetalsEA"

CTrade trade;

//==================================================================
// INPUTS — NINGÚN PARÁMETRO DE RIESGO, SL/TP, HORARIO O FILTRO
// ESTÁ HARDCODEADO. TODO ES CONFIGURABLE DESDE AQUÍ.
// Un símbolo o bróker nuevo = un preset nuevo (.set), no un cambio de código.
//==================================================================

input group "=== IDENTIFICACIÓN DE LA INSTANCIA ==="
input long   InpMagicNumber          = 202609020;   // Número mágico único (usar uno distinto por símbolo/instancia)
input string InpTradeComment         = "ScalpMetalsEA"; // Comentario de las órdenes

input group "=== TIMEFRAME DE ANÁLISIS ==="
input ENUM_TIMEFRAMES InpAnalysisTF  = PERIOD_M5;    // Timeframe usado para calcular la señal y disparar la gestión (M1-M5 recomendado)

input group "=== SEÑAL: BANDAS DE BOLLINGER + RSI (reversión a la media) ==="
input int    InpBBPeriod             = 20;           // Periodo de la media móvil de las Bandas de Bollinger
input double InpBBDeviation          = 2.0;          // Desviación estándar de las bandas
input int    InpRSIPeriod            = 14;           // Periodo del RSI
input double InpRSIOversold          = 30.0;         // Umbral de sobreventa (señal de compra)
input double InpRSIOverbought        = 70.0;         // Umbral de sobrecompra (señal de venta)
input bool   InpRequireRejectionCandle = true;       // Exigir vela de rechazo (cierre dentro de la banda) para confirmar

input group "=== FILTRO DE VOLATILIDAD (ATR) ==="
input int    InpATRPeriod            = 14;           // Periodo del ATR
input double InpATRMinPoints         = 50;            // ATR mínimo en puntos (evita operar en mercado "muerto")
input double InpATRMaxPoints         = 900;           // ATR máximo en puntos (evita operar en picos anómalos de volatilidad)
// SUPUESTO DECLARADO: estos valores de ATR en puntos son un punto de partida orientativo,
// NO un dato de mercado verificado. Deben calibrarse con datos históricos reales del símbolo
// y bróker específicos antes de operar (ver diagnóstico E0 en el log y LEEME.md).
// OJO: un "punto" vale distinto en un bróker de 2 decimales (0.01) y en uno de 3 (0.001).

input group "=== GESTIÓN DE RIESGO: SIZING Y SL/TP ==="
input double InpRiskPercentPerTrade  = 1.0;   // % del capital arriesgado por operación (perfil agresivo)
input double InpMaxRiskPercentCap    = 2.0;   // Techo de seguridad absoluto: nunca se arriesga más que esto, aunque el input anterior se configure más alto
input double InpSL_ATR_Multiplier    = 1.2;   // Distancia de Stop Loss = ATR actual * este multiplicador
input double InpMinSLPoints          = 80;    // Distancia mínima de SL en puntos (evita SL irreales por ATR muy bajo)
input double InpRiskRewardRatio      = 1.3;   // Relación Riesgo:Beneficio mínima aceptable (TP = SL * este ratio)
input double InpMaxLotSize           = 5.0;   // Techo absoluto de volumen por operación (protección adicional)

input group "=== GESTIÓN DE RIESGO: PROTECCIÓN DE GANANCIAS ==="
input bool   InpUseBreakeven         = true;  // Activar movimiento a break-even
input double InpBreakevenTriggerPoints = 60;  // Puntos de ganancia flotante para mover SL a break-even
input double InpBreakevenLockPoints  = 5;     // Puntos de beneficio asegurados al activar break-even
input bool   InpUseTrailingStop      = true;  // Activar trailing stop
input double InpTrailingStartPoints  = 100;   // Puntos de ganancia para empezar a "trailear"
input double InpTrailingStepPoints   = 30;    // Distancia del trailing stop al precio, en puntos

input group "=== GESTIÓN DE POSICIONES (por cierre de vela y por nivel, nunca por tick) ==="
input double InpMinSLImprovementPoints = 30;  // Mejora mínima del SL (puntos) para enviar una modificación al servidor
input int    InpStalePositionHours     = 0;   // Alertar si una posición del EA lleva más de N horas abierta (0 = desactivado)
// REGLA DE ESTÁNDAR: nunca se modifican órdenes por tick. La gestión se evalúa una vez por
// vela del timeframe de análisis y sólo se envía ORDER_MODIFY si el SL mejora al menos
// InpMinSLImprovementPoints. El número de modificaciones por día se registra en el CSV
// (columna modify_hoy) y en el heartbeat, para medir cada versión contra el límite del bróker.

input group "=== LÍMITES DE DRAWDOWN (obligatorios, no desactivables) ==="
input double InpMaxDailyDrawdownPercent  = 5.0;   // % máximo de pérdida diaria antes de detener el EA por el resto del día
input double InpMaxGlobalDrawdownPercent = 12.0;  // % máximo de pérdida desde el pico de equity antes de detener el EA por completo
input bool   InpCloseAllOnGlobalLimit    = true;  // Si se alcanza el límite global, cerrar también las posiciones abiertas
input bool   InpPauseOnExternalClose     = true;  // Si una posición del EA se cierra desde fuera (cliente/móvil/web), pausar nuevas entradas hasta rearme manual

input group "=== FILTROS DE EJECUCIÓN ==="
input double InpMaxSpreadPoints      = 200;   // Spread máximo permitido, en puntos, para abrir nuevas operaciones
// SUPUESTO DECLARADO: 200 puntos es un valor de partida genérico (no un spread típico verificado
// de ningún bróker/símbolo concreto). El spread real de XAUUSD/XAGUSD varía enormemente entre
// brókers (cuentas ECN vs. cuentas estándar) y debe calibrarse observando el spread real del símbolo.
input int    InpMaxPositionsPerSymbol = 1;    // Máximo de posiciones simultáneas abiertas por el EA en este símbolo
input int    InpSlippagePoints        = 20;   // Desviación máxima de precio (slippage) tolerada al enviar órdenes
input int    InpMaxOrderRetries       = 3;    // Reintentos ante requote/error transitorio del bróker

input group "=== FILTRO DE HORARIO (hora del SERVIDOR del bróker, no la local) ==="
input bool   InpUseSessionFilter     = true;  // Activar filtro de ventanas horarias de negociación
input int    InpSession1StartHour    = 8;     // Inicio ventana 1 (ej. apertura de Londres) — CALIBRAR según GMT offset del bróker
input int    InpSession1EndHour      = 11;    // Fin ventana 1
input bool   InpUseSession2          = true;  // Activar segunda ventana horaria
input int    InpSession2StartHour    = 13;    // Inicio ventana 2 (ej. solapamiento Londres/NY)
input int    InpSession2EndHour      = 16;    // Fin ventana 2
// SUPUESTO DECLARADO: las horas por defecto asumen un servidor en GMT/GMT+2 aproximadamente
// referenciando Londres 08-11h y solapamiento Londres/NY 13-16h. CADA bróker publica su propia
// hora de servidor (a menudo GMT+2/GMT+3, con o sin horario de verano). Es obligatorio verificar
// la hora de servidor real (Herramientas > Opciones, o comparando reloj del terminal) antes de operar.

input group "=== FILTRO DE ROLLOVER Y BORDES DE SEMANA ==="
input bool   InpAvoidRollover        = true;  // Evitar operar durante el rollover diario (liquidez irregular)
input int    InpRolloverStartHour    = 22;    // Inicio ventana de rollover (hora servidor)
input int    InpRolloverEndHour      = 23;    // Fin ventana de rollover (hora servidor)
input bool   InpAvoidMondayOpenGap   = true;  // Evitar operar en la primera hora tras la apertura del domingo/lunes
input int    InpMondayAvoidUntilHour = 1;     // No operar hasta esta hora (servidor) tras la reapertura semanal
input bool   InpAvoidFridayClose     = true;  // Evitar abrir operaciones nuevas cerca del cierre semanal del viernes
input int    InpFridayCutoffHour     = 20;    // A partir de esta hora del viernes (servidor) no se abren nuevas operaciones

input group "=== FILTRO DE NOTICIAS DE ALTO IMPACTO ==="
input bool   InpUseEconomicCalendar  = true;   // Usar el Calendario Económico nativo de MT5 (requiere datos de calendario sincronizados)
input int    InpNewsMinutesBefore    = 15;     // Minutos antes de una noticia de alto impacto en los que se bloquean entradas
input int    InpNewsMinutesAfter     = 15;     // Minutos después de una noticia de alto impacto en los que se bloquean entradas
input string InpNewsCurrency         = "USD";  // Divisa cuyo calendario se filtra (USD es la relevante para XAUUSD/XAGUSD)
// NOTA IMPORTANTE: el Calendario Económico de MT5 depende de que el terminal tenga los datos
// sincronizados con el servidor (normalmente requiere conexión a una cuenta real/demo activa;
// en el Strategy Tester su disponibilidad depende de la versión de terminal/build). Si la API
// no devuelve eventos, el EA lo registra en el log y CONTINÚA operando sin este filtro: no debe
// asumirse que "sin eventos devueltos" equivale a "sin noticias". Se recomienda complementar
// con supervisión manual del calendario económico real durante las primeras semanas de uso.

input group "=== REGISTRO CSV Y HEARTBEAT ==="
input bool   InpWriteCsv             = true;   // Escribir CSV por operación (un archivo por corrida, carpeta por versión)
input bool   InpCsvInCommonFolder    = true;   // true = <Datos>\Common\Files\ScalpMetalsEA\vX.XX ; false = <Datos>\MQL5\Files\... (en el tester, carpeta del agente)
input int    InpHeartbeatMinutes     = 60;     // Minutos entre latidos (0 = desactivar heartbeat). Se registra en log y CSV
input double InpMinMarginLevelPct    = 300.0;  // Alertar en el heartbeat si el nivel de margen (%) baja de este valor con posiciones abiertas (0 = desactivado)

input group "=== MANTENIMIENTO ==="
input bool   InpResetGlobalHalt      = false;  // PON true, APLICA y VUELVE A PONER false: rearma el candado global y la pausa por cierre externo

input group "=== VARIOS ==="
input bool   InpVerboseLogging       = true;   // Registrar en el log el motivo cuando NO se opera

//==================================================================
// VARIABLES GLOBALES DEL PROGRAMA
//==================================================================
int    hBB   = INVALID_HANDLE;   // handle Bandas de Bollinger
int    hRSI  = INVALID_HANDLE;   // handle RSI
int    hATR  = INVALID_HANDLE;   // handle ATR
datetime g_lastBarTime = 0;      // control de nueva vela (señal y gestión)
string   g_gvPrefix = "";        // prefijo de variables globales de terminal (persistentes y compartidas entre instancias del EA)
bool     g_dailyHaltAlerted  = false;
bool     g_globalHaltAlerted = false;
bool     g_extPauseAlerted   = false;
int      g_csvHandle = INVALID_HANDLE;
string   g_csvPath   = "";
datetime g_lastHeartbeatLocal = 0;

//+------------------------------------------------------------------+
//| OnInit                                                            |
//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpSlippagePoints);
   trade.SetTypeFillingBySymbol(_Symbol);
   trade.SetAsyncMode(false);

   hBB  = iBands(_Symbol, InpAnalysisTF, InpBBPeriod, 0, InpBBDeviation, PRICE_CLOSE);
   hRSI = iRSI(_Symbol, InpAnalysisTF, InpRSIPeriod, PRICE_CLOSE);
   hATR = iATR(_Symbol, InpAnalysisTF, InpATRPeriod);

   if(hBB == INVALID_HANDLE || hRSI == INVALID_HANDLE || hATR == INVALID_HANDLE)
   {
      Print("ERROR CRÍTICO: no se pudieron crear los handles de indicadores. Abortando inicialización.");
      return INIT_FAILED;
   }

   // Prefijo de variables globales de terminal: compartido a nivel de CUENTA (login),
   // de forma que si el EA se adjunta simultáneamente a XAUUSD y XAGUSD, ambas instancias
   // comparten el mismo estado de drawdown diario/global (el drawdown es una propiedad de la
   // cuenta, no de un símbolo individual). El login sólo vive dentro del terminal: nunca se
   // escribe en el CSV ni en los documentos.
   g_gvPrefix = StringFormat("ScalpMetalsEA_%d_", (int)AccountInfoInteger(ACCOUNT_LOGIN));

   InitRiskTrackingIfNeeded();

   if(InpResetGlobalHalt)
   {
      GlobalVariableSet(GVName("GlobalHalted"), 0.0);
      GlobalVariableSet(GVName("ExtPaused"),    0.0);
      GlobalVariableSet(GVName("EquityPeak"),   AccountInfoDouble(ACCOUNT_EQUITY));
      string warn = "REARME MANUAL: candado global y pausa por cierre externo rearmados; pico de equity reiniciado al equity actual. "
                    "VUELVE A PONER InpResetGlobalHalt=false, de lo contrario cada reinicio del EA volverá a rearmar los candados.";
      Print(warn);
      Alert(warn);
   }

   CsvOpen();
   PrintDiagnosticE0();
   CsvRow("INIT", 0, "", 0, 0, 0, 0, 0, 0, 0, 0,
          StringFormat("inicio EA v%s TF=%s magic=%d reset_candados=%s",
                       EA_VERSION, EnumToString(InpAnalysisTF), (int)InpMagicNumber, InpResetGlobalHalt ? "si" : "no"), 0);

   if(InpHeartbeatMinutes > 0)
      EventSetTimer(60); // el temporizador comprueba cada minuto si toca latido (usa hora LOCAL, que avanza aunque el mercado esté cerrado)

   PrintFormat("%s v%s inicializado en %s | Magic=%d | TF análisis=%s | CSV=%s",
               EA_NAME, EA_VERSION, _Symbol, (int)InpMagicNumber, EnumToString(InpAnalysisTF),
               (g_csvHandle == INVALID_HANDLE ? "desactivado" : g_csvPath));
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| OnDeinit                                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   CsvRow("DEINIT", 0, "", 0, 0, 0, 0, 0, 0, 0, 0, StringFormat("motivo_deinit=%d", reason), 0);
   CsvClose();
   if(hBB  != INVALID_HANDLE) IndicatorRelease(hBB);
   if(hRSI != INVALID_HANDLE) IndicatorRelease(hRSI);
   if(hATR != INVALID_HANDLE) IndicatorRelease(hATR);
}

//+------------------------------------------------------------------+
//| OnTimer — heartbeat (independiente de la llegada de ticks)        |
//+------------------------------------------------------------------+
void OnTimer()
{
   if(InpHeartbeatMinutes <= 0) return;
   datetime nowLocal = TimeLocal();
   if(g_lastHeartbeatLocal != 0 && nowLocal - g_lastHeartbeatLocal < InpHeartbeatMinutes * 60)
      return;
   g_lastHeartbeatLocal = nowLocal;
   Heartbeat();
}

//+------------------------------------------------------------------+
//| OnTick — orquestador principal. Delega en los módulos.            |
//+------------------------------------------------------------------+
void OnTick()
{
   // 0) Control de nueva vela ANTES de cualquier filtro: tanto la gestión de posiciones como la
   //    evaluación de señal ocurren una sola vez por vela del timeframe de análisis. Así no se
   //    modifican órdenes por tick ni se evalúa la señal a mitad de vela por culpa de un filtro
   //    que bloqueó el primer tick (comportamiento de v1.00).
   bool newBar = IsNewBar();

   // 1) Gestión de riesgo global: actualizar tracking de equity y comprobar límites.
   //    Esto se hace SIEMPRE, en cada tick, para detectar el cruce de un límite en tiempo real.
   UpdateEquityTracking();

   bool dailyHalted  = IsDailyDrawdownExceeded();
   bool globalHalted = IsGlobalDrawdownExceeded();

   if(globalHalted)
   {
      HandleGlobalHalt();
      // Aunque el trading esté detenido, seguimos gestionando (breakeven/trailing) las
      // posiciones que pudieran quedar abiertas, salvo que el input pida cerrarlas todas.
      if(!InpCloseAllOnGlobalLimit && newBar)
         ManageOpenPositions();
      return;
   }

   if(IsExternallyPaused())
   {
      if(!g_extPauseAlerted)
      {
         string msg = StringFormat("[%s] PAUSA POR CIERRE EXTERNO: una posición del EA fue cerrada desde fuera. No se abren nuevas operaciones hasta rearme manual (InpResetGlobalHalt).", _Symbol);
         Print(msg);
         Alert(msg);
         g_extPauseAlerted = true;
      }
      if(newBar) ManageOpenPositions();
      return;
   }

   if(dailyHalted)
   {
      if(!g_dailyHaltAlerted)
      {
         string msg = StringFormat("[%s] LÍMITE DE DRAWDOWN DIARIO ALCANZADO (%.2f%%). EA detiene nuevas operaciones hasta el próximo día.",
                                    _Symbol, InpMaxDailyDrawdownPercent);
         Print(msg);
         Alert(msg);
         CsvRow("HALT_DIARIO", 0, "", 0, 0, 0, 0, 0, 0, 0, 0, "limite de drawdown diario alcanzado", 0);
         g_dailyHaltAlerted = true;
      }
      if(newBar) ManageOpenPositions(); // seguimos protegiendo lo abierto, pero no abrimos nada nuevo
      return;
   }

   // 2) Módulo de filtros de mercado: ¿puede el EA siquiera considerar operar ahora?
   if(!IsMarketOpen())
   {
      if(newBar) LogSkip("Mercado cerrado o sin cotización reciente (fin de semana / símbolo inactivo).");
      return;
   }

   // Gestión de posiciones existentes: una vez por vela, por nivel. Nunca por tick.
   if(newBar)
      ManageOpenPositions();

   // Todo lo que sigue (filtros de entrada y señal) se evalúa sólo en el primer tick de cada vela.
   if(!newBar)
      return;

   bool entryWindowOk = true;
   string skipReason = "";

   if(!IsWithinTradingSession(TimeCurrent()))
   {
      entryWindowOk = false;
      skipReason = "Fuera de la ventana horaria de negociación configurada.";
   }
   else if(InpAvoidRollover && IsRolloverWindow(TimeCurrent()))
   {
      entryWindowOk = false;
      skipReason = "Ventana de rollover diario (liquidez irregular).";
   }
   else if(IsWeekEdgeBlocked(TimeCurrent()))
   {
      entryWindowOk = false;
      skipReason = "Borde de sesión semanal (apertura dominical o cierre de viernes).";
   }
   else if(!IsSpreadAcceptable())
   {
      entryWindowOk = false;
      skipReason = StringFormat("Spread actual (%d pts) supera el máximo permitido (%.0f pts).",
                                 (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD), InpMaxSpreadPoints);
   }
   else if(InpUseEconomicCalendar && IsNewsBlackout())
   {
      entryWindowOk = false;
      skipReason = "Ventana de bloqueo por noticia de alto impacto (calendario económico).";
   }

   if(!entryWindowOk)
   {
      LogSkip(skipReason);
      return;
   }

   double atrPoints = 0.0;
   if(!IsVolatilityAcceptable(atrPoints))
   {
      LogSkip(StringFormat("ATR actual (%.1f pts) fuera del rango de volatilidad aceptable [%.1f, %.1f].",
                            atrPoints, InpATRMinPoints, InpATRMaxPoints));
      return;
   }

   if(CountEAPositions() >= InpMaxPositionsPerSymbol)
   {
      LogSkip("Ya hay el máximo de posiciones abiertas permitidas para este símbolo.");
      return;
   }

   // 3) Módulo de señal
   int signal = EvaluateSignal();
   if(signal == 0)
      return;

   // 4) Módulo de gestión de riesgo: calcular distancias y tamaño de posición
   double slPoints = GetStopLossDistancePoints(atrPoints);
   double tpPoints = slPoints * InpRiskRewardRatio;
   double lots     = CalculateLotSize(slPoints);

   if(lots <= 0.0)
   {
      LogSkip("Tamaño de posición calculado es 0 (capital insuficiente para el riesgo configurado o límites de bróker). No se opera.");
      return;
   }

   // 5) Módulo de ejecución
   if(signal > 0)
      ExecuteMarketOrder(ORDER_TYPE_BUY, lots, slPoints, tpPoints, atrPoints);
   else
      ExecuteMarketOrder(ORDER_TYPE_SELL, lots, slPoints, tpPoints, atrPoints);
}

//+------------------------------------------------------------------+
//| OnTradeTransaction — registra cierres (SL/TP/EA/externos) en CSV  |
//| y activa la pausa por cierre externo.                             |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest     &request,
                        const MqlTradeResult      &result)
{
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;
   if(HistoryDealGetString(trans.deal, DEAL_SYMBOL) != _Symbol) return;
   if(HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != InpMagicNumber) return;

   long entry = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_OUT_BY) return;

   double profit = HistoryDealGetDouble(trans.deal, DEAL_PROFIT);
   double swap   = HistoryDealGetDouble(trans.deal, DEAL_SWAP);
   double comm   = HistoryDealGetDouble(trans.deal, DEAL_COMMISSION);
   double vol    = HistoryDealGetDouble(trans.deal, DEAL_VOLUME);
   double price  = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   long   reason = HistoryDealGetInteger(trans.deal, DEAL_REASON);
   long   dtype  = HistoryDealGetInteger(trans.deal, DEAL_TYPE);
   ulong  posId  = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);

   // El deal de salida de una compra es de tipo SELL y viceversa.
   string side = (dtype == DEAL_TYPE_SELL) ? "CIERRE_BUY" : "CIERRE_SELL";
   string reasonStr = EnumToString((ENUM_DEAL_REASON)reason);

   CsvRow("CLOSE", posId, side, vol, price, 0, 0, 0, profit, swap, comm, reasonStr, 0);
   PrintFormat("Cierre registrado: posición #%I64u %s %.2f lotes @ %s | beneficio=%.2f swap=%.2f comision=%.2f | motivo=%s",
               posId, side, vol, DoubleToString(price, (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS)),
               profit, swap, comm, reasonStr);

   // Cierre externo = pausa (regla de estándar). SL, TP, stop-out y cierres del propio EA no cuentan.
   if(InpPauseOnExternalClose &&
      (reason == DEAL_REASON_CLIENT || reason == DEAL_REASON_MOBILE || reason == DEAL_REASON_WEB))
   {
      GlobalVariableSet(GVName("ExtPaused"), 1.0);
      CsvRow("PAUSA_EXTERNA", posId, side, vol, price, 0, 0, 0, profit, swap, comm,
             "posicion cerrada desde fuera del EA: pausa hasta rearme manual", 0);
   }
}

//+------------------------------------------------------------------+
//|                                                                    |
//|  MÓDULO 1: FILTROS DE MERCADO                                     |
//|  (horario, spread, volatilidad, noticias, estado del mercado)     |
//|                                                                    |
//+------------------------------------------------------------------+

bool IsMarketOpen()
{
   // No hay cotización si el último tick es muy antiguo (símbolo suspendido/mercado cerrado)
   // o si el bróker marca la sesión de trading como cerrada para este momento.
   datetime lastTick = (datetime)SymbolInfoInteger(_Symbol, SYMBOL_TIME);
   if(TimeCurrent() - lastTick > 300) // más de 5 minutos sin tick nuevo => sospechoso de mercado cerrado
      return false;

   datetime from, to;
   if(!SymbolInfoSessionTrade(_Symbol, (ENUM_DAY_OF_WEEK)TimeDayOfWeek(TimeCurrent()), 0, from, to))
      return false; // sin sesión de trading definida para hoy (ej. sábado/domingo en muchos brókers)

   return true;
}

bool IsWithinTradingSession(datetime t)
{
   if(!InpUseSessionFilter)
      return true;

   int h = TimeHourOf(t);

   bool inSession1 = (h >= InpSession1StartHour && h < InpSession1EndHour);
   bool inSession2 = InpUseSession2 && (h >= InpSession2StartHour && h < InpSession2EndHour);

   return (inSession1 || inSession2);
}

bool IsRolloverWindow(datetime t)
{
   int h = TimeHourOf(t);
   if(InpRolloverStartHour <= InpRolloverEndHour)
      return (h >= InpRolloverStartHour && h < InpRolloverEndHour);
   // ventana que cruza medianoche
   return (h >= InpRolloverStartHour || h < InpRolloverEndHour);
}

bool IsWeekEdgeBlocked(datetime t)
{
   int dow = TimeDayOfWeek(t);
   int h   = TimeHourOf(t);

   if(InpAvoidMondayOpenGap && dow == 1 && h < InpMondayAvoidUntilHour)
      return true;
   if(InpAvoidFridayClose && dow == 5 && h >= InpFridayCutoffHour)
      return true;
   // Domingo: la mayoría de brókers de metales reabren tarde el domingo; por seguridad,
   // si aún así hay cotización un domingo, se trata igual que apertura semanal.
   if(InpAvoidMondayOpenGap && dow == 0)
      return true;

   return false;
}

bool IsSpreadAcceptable()
{
   long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   return (spread > 0 && spread <= (long)InpMaxSpreadPoints);
}

bool IsVolatilityAcceptable(double &atrPointsOut)
{
   double atrBuf[];
   ArraySetAsSeries(atrBuf, true);
   if(CopyBuffer(hATR, 0, 1, 1, atrBuf) <= 0)
   {
      atrPointsOut = 0.0;
      return false; // sin datos de ATR, por seguridad no operamos
   }
   double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   atrPointsOut = atrBuf[0] / point;

   return (atrPointsOut >= InpATRMinPoints && atrPointsOut <= InpATRMaxPoints);
}

// Filtro de noticias de alto impacto usando el Calendario Económico nativo de MT5.
// Si el terminal no tiene datos de calendario sincronizados, la función registra un
// aviso UNA VEZ y devuelve false (no bloquea) para no dejar el EA inoperante de forma
// silenciosa por falta de datos; esto se documenta explícitamente como limitación.
bool IsNewsBlackout()
{
   static bool warnedNoCalendar = false;

   datetime from = TimeCurrent() - (InpNewsMinutesAfter + 5) * 60;
   datetime to   = TimeCurrent() + (InpNewsMinutesBefore + 5) * 60;

   MqlCalendarValue values[];
   int total = CalendarValueHistory(values, from, to, NULL, InpNewsCurrency);

   if(total <= 0)
   {
      if(!warnedNoCalendar && InpVerboseLogging)
      {
         Print("AVISO: el Calendario Económico no devolvió eventos (puede no estar disponible en este ",
               "entorno/Strategy Tester, o no haber noticias en la ventana consultada). El filtro de ",
               "noticias NO puede garantizar protección en este momento; considérese supervisión manual.");
         warnedNoCalendar = true;
      }
      return false;
   }

   for(int i = 0; i < total; i++)
   {
      MqlCalendarEvent evt;
      if(!CalendarEventById(values[i].event_id, evt))
         continue;

      if(evt.importance != CALENDAR_IMPORTANCE_HIGH)
         continue;

      datetime eventTime = values[i].time;
      datetime blockFrom = eventTime - InpNewsMinutesBefore * 60;
      datetime blockTo   = eventTime + InpNewsMinutesAfter  * 60;

      if(TimeCurrent() >= blockFrom && TimeCurrent() <= blockTo)
         return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//|                                                                    |
//|  MÓDULO 2: SEÑAL DE ENTRADA                                       |
//|  Reversión a la media: precio toca banda exterior + RSI en        |
//|  extremo + (opcional) vela de rechazo que cierra dentro de banda. |
//|  Se evalúa SIEMPRE sobre velas YA CERRADAS (índice 1), nunca      |
//|  sobre la vela en formación (índice 0), para evitar look-ahead.   |
//|                                                                    |
//+------------------------------------------------------------------+
int EvaluateSignal()
{
   double upper[], lower[], middle[], rsi[];
   double h[], l[], o[], c[];
   ArraySetAsSeries(upper, true);  ArraySetAsSeries(lower, true);  ArraySetAsSeries(middle, true);
   ArraySetAsSeries(rsi, true);
   ArraySetAsSeries(h, true); ArraySetAsSeries(l, true); ArraySetAsSeries(o, true); ArraySetAsSeries(c, true);

   if(CopyBuffer(hBB, 1, 0, 3, upper)  <= 0) return 0; // buffer 1 = banda superior
   if(CopyBuffer(hBB, 2, 0, 3, lower)  <= 0) return 0; // buffer 2 = banda inferior
   if(CopyBuffer(hBB, 0, 0, 3, middle) <= 0) return 0; // buffer 0 = media central
   if(CopyBuffer(hRSI, 0, 0, 3, rsi)   <= 0) return 0;

   if(CopyHigh(_Symbol, InpAnalysisTF, 0, 3, h)  <= 0) return 0;
   if(CopyLow(_Symbol,  InpAnalysisTF, 0, 3, l)  <= 0) return 0;
   if(CopyOpen(_Symbol, InpAnalysisTF, 0, 3, o)  <= 0) return 0;
   if(CopyClose(_Symbol,InpAnalysisTF, 0, 3, c)  <= 0) return 0;

   // índice 1 = última vela cerrada
   bool touchedLower = (l[1] <= lower[1]);
   bool touchedUpper = (h[1] >= upper[1]);
   bool rsiOversold   = (rsi[1] <= InpRSIOversold);
   bool rsiOverbought = (rsi[1] >= InpRSIOverbought);

   bool bullishRejection = (c[1] > lower[1]) && (c[1] > o[1]);
   bool bearishRejection = (c[1] < upper[1]) && (c[1] < o[1]);

   bool buySignal  = touchedLower && rsiOversold   && (!InpRequireRejectionCandle || bullishRejection);
   bool sellSignal = touchedUpper && rsiOverbought && (!InpRequireRejectionCandle || bearishRejection);

   // Si por alguna anomalía ambas condiciones se cumplieran a la vez, no se opera (ambigüedad = abstención).
   if(buySignal && !sellSignal) return 1;
   if(sellSignal && !buySignal) return -1;
   return 0;
}

//+------------------------------------------------------------------+
//|                                                                    |
//|  MÓDULO 3: GESTIÓN DE RIESGO                                      |
//|  (sizing dinámico, distancias de SL/TP, límites de drawdown)      |
//|                                                                    |
//+------------------------------------------------------------------+

// Distancia mínima de SL que el bróker acepta, en puntos, para una orden a mercado.
// El SL de una compra se mide desde el Bid pero la orden se abre al Ask (y al revés en la venta),
// por lo que a stops/freeze level hay que sumarle el spread actual para que la distancia efectiva
// respete el mínimo. Se añade 1 punto de margen.
double BrokerMinStopDistancePoints()
{
   long stops  = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   long freeze = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL);
   long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   return (double)(MathMax(stops, freeze) + spread + 1);
}

double GetStopLossDistancePoints(double atrPoints)
{
   double slFromATR = atrPoints * InpSL_ATR_Multiplier;
   double sl = MathMax(slFromATR, InpMinSLPoints);

   double minBroker = BrokerMinStopDistancePoints();
   if(sl < minBroker)
   {
      if(InpVerboseLogging)
         PrintFormat("SL calculado (%.1f pts) por debajo del mínimo del bróker (stops/freeze level + spread = %.0f pts): se ajusta al mínimo ANTES de calcular el lote.",
                     sl, minBroker);
      sl = minBroker;
   }
   return sl;
}

// Calcula el volumen (lotes) de forma que la pérdida en caso de tocar el SL sea
// aproximadamente InpRiskPercentPerTrade % del BALANCE actual, respetando el techo
// de seguridad InpMaxRiskPercentCap y los límites de volumen del símbolo/bróker.
double CalculateLotSize(double slPoints)
{
   double riskPercent = MathMin(InpRiskPercentPerTrade, InpMaxRiskPercentCap);
   double balance     = AccountInfoDouble(ACCOUNT_BALANCE);
   double riskMoney   = balance * (riskPercent / 100.0);

   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double point     = SymbolInfoDouble(_Symbol, SYMBOL_POINT);

   if(tickValue <= 0 || tickSize <= 0 || point <= 0)
   {
      Print("ERROR: no se pudieron leer las propiedades del símbolo para calcular el tamaño de posición.");
      return 0.0;
   }

   double slPriceDistance = slPoints * point;
   double valuePerLot = (slPriceDistance / tickSize) * tickValue;
   if(valuePerLot <= 0)
      return 0.0;

   double lots = riskMoney / valuePerLot;

   double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   lots = MathFloor(lots / lotStep) * lotStep;
   lots = MathMin(lots, InpMaxLotSize);
   lots = MathMin(lots, maxLot);

   if(lots < minLot)
      return 0.0; // el riesgo configurado no alcanza ni el lote mínimo del bróker: abstenerse, no forzar

   return NormalizeDouble(lots, 2);
}

// --- Tracking de equity/balance para drawdown, persistente entre instancias (GlobalVariable) ---

string GVName(string key) { return g_gvPrefix + key; }

double GVGetOrInit(string key, double initValue)
{
   if(GlobalVariableCheck(GVName(key)))
      return GlobalVariableGet(GVName(key));
   GlobalVariableSet(GVName(key), initValue);
   return initValue;
}

void InitRiskTrackingIfNeeded()
{
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
   GVGetOrInit("DayStartBalance", balance);
   GVGetOrInit("DayStamp", (double)(TimeCurrent() / 86400));
   GVGetOrInit("EquityPeak", equity);
   GVGetOrInit("GlobalHalted", 0.0);
   GVGetOrInit("ExtPaused", 0.0);
   GVGetOrInit("ModifyToday", 0.0);
}

void UpdateEquityTracking()
{
   double today = MathFloor((double)TimeCurrent() / 86400.0);
   double storedDay = GVGetOrInit("DayStamp", today);

   if(today != storedDay)
   {
      // Cierre de día: registrar resumen (neto del día vs balance inicial y ORDER_MODIFY del día)
      // ANTES de reiniciar contadores.
      double dayStart = GVGetOrInit("DayStartBalance", AccountInfoDouble(ACCOUNT_BALANCE));
      double balance  = AccountInfoDouble(ACCOUNT_BALANCE);
      CsvRow("DIA", 0, "", 0, 0, 0, 0, 0, balance - dayStart, 0, 0,
             StringFormat("cierre de dia: balance_inicial=%.2f balance_final=%.2f modify_hoy=ORDER_MODIFY del dia", dayStart, balance), 0);

      // Nuevo día de trading: reiniciar el contador de drawdown diario y el de modificaciones.
      GlobalVariableSet(GVName("DayStamp"), today);
      GlobalVariableSet(GVName("DayStartBalance"), balance);
      GlobalVariableSet(GVName("ModifyToday"), 0.0);
      g_dailyHaltAlerted = false;
      if(InpVerboseLogging)
         Print("Nuevo día de trading detectado: contadores de drawdown diario y de ORDER_MODIFY reiniciados.");
   }

   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double peak   = GVGetOrInit("EquityPeak", equity);
   if(equity > peak)
      GlobalVariableSet(GVName("EquityPeak"), equity);
}

bool IsDailyDrawdownExceeded()
{
   double dayStart = GVGetOrInit("DayStartBalance", AccountInfoDouble(ACCOUNT_BALANCE));
   double equity   = AccountInfoDouble(ACCOUNT_EQUITY);
   if(dayStart <= 0) return false;

   double ddPercent = (dayStart - equity) / dayStart * 100.0;
   return (ddPercent >= InpMaxDailyDrawdownPercent);
}

bool IsGlobalDrawdownExceeded()
{
   if(GVGetOrInit("GlobalHalted", 0.0) >= 1.0)
      return true; // una vez detenido globalmente, permanece detenido hasta rearme manual (InpResetGlobalHalt)

   double peak   = GVGetOrInit("EquityPeak", AccountInfoDouble(ACCOUNT_EQUITY));
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(peak <= 0) return false;

   double ddPercent = (peak - equity) / peak * 100.0;
   if(ddPercent >= InpMaxGlobalDrawdownPercent)
   {
      GlobalVariableSet(GVName("GlobalHalted"), 1.0);
      CsvRow("HALT_GLOBAL", 0, "", 0, 0, 0, 0, 0, 0, 0, 0,
             StringFormat("drawdown desde pico %.2f%% >= %.2f%%", ddPercent, InpMaxGlobalDrawdownPercent), 0);
      return true;
   }
   return false;
}

bool IsExternallyPaused()
{
   return (GVGetOrInit("ExtPaused", 0.0) >= 1.0);
}

void HandleGlobalHalt()
{
   if(!g_globalHaltAlerted)
   {
      string msg = StringFormat("[%s] LÍMITE DE DRAWDOWN GLOBAL ALCANZADO (%.2f%%). EA DETENIDO POR COMPLETO. ",
                                 _Symbol, InpMaxGlobalDrawdownPercent);
      msg += InpCloseAllOnGlobalLimit ? "Cerrando todas las posiciones abiertas." :
                                         "Las posiciones abiertas se mantienen (según configuración) — revísense manualmente.";
      msg += " Rearme: InpResetGlobalHalt=true, aplicar, y volver a false.";
      Print(msg);
      Alert(msg);
      g_globalHaltAlerted = true;
   }
   if(InpCloseAllOnGlobalLimit)
      CloseAllEAPositions("Límite de drawdown global alcanzado");
}

//+------------------------------------------------------------------+
//|                                                                    |
//|  MÓDULO 4: EJECUCIÓN                                              |
//|  (envío de órdenes, manejo de errores/requotes, gestión de        |
//|   posiciones abiertas: break-even y trailing stop)                |
//|                                                                    |
//+------------------------------------------------------------------+

bool ExecuteMarketOrder(ENUM_ORDER_TYPE type, double lots, double slPoints, double tpPoints, double atrPoints)
{
   double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   int    digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

   for(int attempt = 1; attempt <= InpMaxOrderRetries; attempt++)
   {
      // Si el spread se ensanchó entre el cálculo del lote y el envío, el SL podría quedar por
      // debajo del mínimo del bróker. No se fuerza ni se agranda el SL (cambiaría el riesgo ya
      // dimensionado): se aborta y se registra.
      double minBroker = BrokerMinStopDistancePoints();
      if(slPoints < minBroker)
      {
         string why = StringFormat("SL %.1f pts < minimo del broker %.0f pts tras cambio de spread; no se opera", slPoints, minBroker);
         Print("ABSTENCIÓN: " + why);
         CsvRow("OPEN_ABORT", 0, EnumToString(type), lots, 0, 0, 0, atrPoints, 0, 0, 0, why, 0);
         return false;
      }

      double price = (type == ORDER_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                                                : SymbolInfoDouble(_Symbol, SYMBOL_BID);

      double sl = (type == ORDER_TYPE_BUY) ? price - slPoints * point : price + slPoints * point;
      double tp = (type == ORDER_TYPE_BUY) ? price + tpPoints * point : price - tpPoints * point;
      sl = NormalizeDouble(sl, digits);
      tp = NormalizeDouble(tp, digits);

      bool ok;
      if(type == ORDER_TYPE_BUY)
         ok = trade.Buy(lots, _Symbol, price, sl, tp, InpTradeComment);
      else
         ok = trade.Sell(lots, _Symbol, price, sl, tp, InpTradeComment);

      uint retcode = trade.ResultRetcode();

      if(ok && (retcode == TRADE_RETCODE_DONE || retcode == TRADE_RETCODE_DONE_PARTIAL))
      {
         PrintFormat("Orden ejecutada: %s %.2f lotes en %s @ %.*f | SL=%.*f TP=%.*f | intento %d",
                     EnumToString(type), trade.ResultVolume(), _Symbol, digits, trade.ResultPrice(),
                     digits, sl, digits, tp, attempt);
         CsvRow("OPEN", trade.ResultOrder(), EnumToString(type), trade.ResultVolume(), trade.ResultPrice(),
                sl, tp, atrPoints, 0, 0, 0, StringFormat("intento %d", attempt), (int)retcode);
         return true;
      }

      // Errores transitorios que justifican reintento
      if(retcode == TRADE_RETCODE_REQUOTE || retcode == TRADE_RETCODE_PRICE_CHANGED ||
         retcode == TRADE_RETCODE_PRICE_OFF || retcode == TRADE_RETCODE_TIMEOUT)
      {
         PrintFormat("Reintentando orden (%s) tras retcode=%d (%s), intento %d/%d",
                     EnumToString(type), retcode, trade.ResultRetcodeDescription(), attempt, InpMaxOrderRetries);
         Sleep(200);
         continue;
      }

      // Error no transitorio (fondos insuficientes, mercado cerrado, volumen inválido, etc.):
      // se registra y NO se reintenta, para no insistir en un error estructural.
      PrintFormat("ERROR al enviar orden %s: retcode=%d (%s). No se reintenta.",
                  EnumToString(type), retcode, trade.ResultRetcodeDescription());
      CsvRow("OPEN_ERR", 0, EnumToString(type), lots, price, sl, tp, atrPoints, 0, 0, 0,
             trade.ResultRetcodeDescription(), (int)retcode);
      return false;
   }

   Print("ERROR: se agotaron los reintentos de envío de orden sin éxito.");
   CsvRow("OPEN_ERR", 0, EnumToString(type), lots, 0, 0, 0, atrPoints, 0, 0, 0, "reintentos agotados", 0);
   return false;
}

int CountEAPositions()
{
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      count++;
   }
   return count;
}

// Gestión de posiciones abiertas. Se llama UNA VEZ POR VELA (nunca por tick) y sólo envía
// ORDER_MODIFY si el nuevo SL mejora el actual al menos InpMinSLImprovementPoints y respeta
// stops/freeze level. Cada modificación exitosa incrementa el contador diario ModifyToday.
void ManageOpenPositions()
{
   double point  = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   int    digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   long   stopsLvl  = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   long   freezeLvl = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL);
   double minDistPts = (double)MathMax(stopsLvl, freezeLvl);

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;

      long   type      = PositionGetInteger(POSITION_TYPE);
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double currentSL = PositionGetDouble(POSITION_SL);
      double currentTP = PositionGetDouble(POSITION_TP);
      double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      bool   isBuy = (type == POSITION_TYPE_BUY);

      double profitPoints = isBuy ? (bid - openPrice) / point
                                  : (openPrice - ask) / point;

      double newSL = currentSL;
      bool modify = false;
      string what = "";

      // --- Break-even ---
      if(InpUseBreakeven && profitPoints >= InpBreakevenTriggerPoints)
      {
         double beSL = isBuy ? openPrice + InpBreakevenLockPoints * point
                             : openPrice - InpBreakevenLockPoints * point;

         bool needsBE = isBuy ? (currentSL < beSL) : (currentSL > beSL || currentSL == 0);
         if(needsBE)
         {
            newSL = beSL;
            modify = true;
            what = "breakeven";
         }
      }

      // --- Trailing stop (sólo una vez superado el umbral de arranque) ---
      if(InpUseTrailingStop && profitPoints >= InpTrailingStartPoints)
      {
         // La distancia de trailing nunca puede ser menor que stops/freeze level: el bróker la rechazaría siempre.
         double trailDist = MathMax(InpTrailingStepPoints, minDistPts + 1);
         double trailSL = isBuy ? bid - trailDist * point
                                : ask + trailDist * point;

         bool improves = isBuy ? (trailSL > newSL) : (trailSL < newSL || newSL == 0);
         if(improves)
         {
            newSL = trailSL;
            modify = true;
            what = "trailing";
         }
      }

      if(!modify)
         continue;

      newSL = NormalizeDouble(newSL, digits);

      // --- Gestión por nivel: sólo modificar si la mejora es significativa ---
      if(currentSL != 0)
      {
         double improvementPts = isBuy ? (newSL - currentSL) / point : (currentSL - newSL) / point;
         if(improvementPts < InpMinSLImprovementPoints)
            continue;
      }

      // --- Respeto de stops/freeze level: el bróker rechaza SL demasiado cerca del precio ---
      double distPts = isBuy ? (bid - newSL) / point : (newSL - ask) / point;
      if(distPts < minDistPts)
      {
         if(InpVerboseLogging)
            PrintFormat("Modificación omitida en #%I64u: nuevo SL a %.1f pts del precio, por debajo de stops/freeze level (%.0f pts).",
                        ticket, distPts, minDistPts);
         continue;
      }

      if(trade.PositionModify(ticket, newSL, currentTP))
      {
         double n = GVGetOrInit("ModifyToday", 0.0) + 1.0;
         GlobalVariableSet(GVName("ModifyToday"), n);
         CsvRow("MODIFY", ticket, isBuy ? "BUY" : "SELL", PositionGetDouble(POSITION_VOLUME),
                isBuy ? bid : ask, newSL, currentTP, 0, 0, 0, 0,
                StringFormat("%s: SL %.*f -> %.*f", what, digits, currentSL, digits, newSL), (int)trade.ResultRetcode());
      }
      else
      {
         PrintFormat("Aviso: no se pudo modificar SL del ticket #%I64u (retcode=%d, %s)",
                     ticket, trade.ResultRetcode(), trade.ResultRetcodeDescription());
         CsvRow("MODIFY_ERR", ticket, isBuy ? "BUY" : "SELL", PositionGetDouble(POSITION_VOLUME),
                isBuy ? bid : ask, newSL, currentTP, 0, 0, 0, 0,
                trade.ResultRetcodeDescription(), (int)trade.ResultRetcode());
      }
   }
}

void CloseAllEAPositions(string reason)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;

      if(!trade.PositionClose(ticket))
         PrintFormat("ERROR al cerrar posición #%I64u por '%s': retcode=%d (%s)",
                     ticket, reason, trade.ResultRetcode(), trade.ResultRetcodeDescription());
      else
         PrintFormat("Posición #%I64u cerrada por: %s", ticket, reason);
      // El cierre en sí (beneficio, swap, comisión) lo registra OnTradeTransaction con motivo DEAL_REASON_EXPERT.
   }
}

//+------------------------------------------------------------------+
//|                                                                    |
//|  MÓDULO 5: REGISTRO (CSV por operación, heartbeat, diagnóstico)   |
//|                                                                    |
//+------------------------------------------------------------------+

// Un archivo por corrida, en carpeta por versión:
//   <Common o MQL5>\Files\ScalpMetalsEA\v1.01\<SIMBOLO>_M<magic>_<AAAAMMDD_HHMMSS>.csv
// Separador ';'. Sin acentos en cabeceras para que abra limpio en cualquier hoja de cálculo.
// Nunca se escribe el número de cuenta.
bool CsvOpen()
{
   if(!InpWriteCsv) return true;

   MqlDateTime t;
   TimeToStruct(TimeCurrent(), t);
   string name = StringFormat("%s\\v%s\\%s_M%d_%04d%02d%02d_%02d%02d%02d.csv",
                              EA_NAME, EA_VERSION, _Symbol, (int)InpMagicNumber,
                              t.year, t.mon, t.day, t.hour, t.min, t.sec);

   int flags = FILE_WRITE | FILE_TXT | FILE_ANSI;
   if(InpCsvInCommonFolder) flags |= FILE_COMMON;

   g_csvHandle = FileOpen(name, flags);
   if(g_csvHandle == INVALID_HANDLE)
   {
      PrintFormat("AVISO: no se pudo abrir el CSV '%s' (error %d). El EA continúa SIN registro CSV.", name, GetLastError());
      return false;
   }
   g_csvPath = name;
   FileWrite(g_csvHandle,
             "evento;hora_servidor;simbolo;ticket;tipo;lotes;precio;sl;tp;atr_pts;spread_pts;balance;equity;beneficio;swap;comision;motivo;retcode;modify_hoy;version");
   FileFlush(g_csvHandle);
   return true;
}

void CsvClose()
{
   if(g_csvHandle != INVALID_HANDLE)
   {
      FileClose(g_csvHandle);
      g_csvHandle = INVALID_HANDLE;
   }
}

void CsvRow(string evento, ulong ticket, string tipo, double lotes, double precio, double sl, double tp,
            double atrPts, double beneficio, double swap, double comision, string motivo, int retcode)
{
   if(g_csvHandle == INVALID_HANDLE) return;

   StringReplace(motivo, ";", ",");
   StringReplace(motivo, "\n", " ");
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

   string line = StringFormat("%s;%s;%s;%I64u;%s;%.2f;%.*f;%.*f;%.*f;%.1f;%d;%.2f;%.2f;%.2f;%.2f;%.2f;%s;%d;%d;%s",
                              evento,
                              TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS),
                              _Symbol,
                              ticket,
                              tipo,
                              lotes,
                              digits, precio,
                              digits, sl,
                              digits, tp,
                              atrPts,
                              (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD),
                              AccountInfoDouble(ACCOUNT_BALANCE),
                              AccountInfoDouble(ACCOUNT_EQUITY),
                              beneficio, swap, comision,
                              motivo,
                              retcode,
                              (int)GVGetOrInit("ModifyToday", 0.0),
                              EA_VERSION);
   FileWrite(g_csvHandle, line);
   FileFlush(g_csvHandle);
}

// Latido periódico: prueba de vida del terminal + alertas por margen bajo y posición estancada.
// La ausencia de latidos en el CSV delata que la máquina o el terminal cayeron.
void Heartbeat()
{
   int    openPos = CountEAPositions();
   double marginLevel = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);
   long   spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   int    modifies = (int)GVGetOrInit("ModifyToday", 0.0);
   string estado = IsGlobalDrawdownExceeded() ? "HALT_GLOBAL" :
                   (IsExternallyPaused() ? "PAUSA_EXTERNA" :
                   (IsDailyDrawdownExceeded() ? "HALT_DIARIO" : "OPERATIVO"));

   string msg = StringFormat("HEARTBEAT [%s] estado=%s | posiciones=%d | equity=%.2f | margen=%.0f%% | spread=%d pts | ORDER_MODIFY hoy=%d | local=%s",
                             _Symbol, estado, openPos, AccountInfoDouble(ACCOUNT_EQUITY),
                             marginLevel, (int)spread, modifies,
                             TimeToString(TimeLocal(), TIME_DATE | TIME_MINUTES));
   Print(msg);
   CsvRow("HEARTBEAT", 0, estado, 0, 0, 0, 0, 0, 0, 0, 0,
          StringFormat("posiciones=%d margen=%.0f%%", openPos, marginLevel), 0);

   if(InpMinMarginLevelPct > 0 && openPos > 0 && marginLevel > 0 && marginLevel < InpMinMarginLevelPct)
   {
      string a = StringFormat("[%s] ALERTA MARGEN BAJO: nivel de margen %.0f%% < %.0f%% con %d posiciones abiertas.",
                              _Symbol, marginLevel, InpMinMarginLevelPct, openPos);
      Print(a);
      Alert(a);
      CsvRow("ALERTA_MARGEN", 0, "", 0, 0, 0, 0, 0, 0, 0, 0, a, 0);
   }

   if(InpStalePositionHours > 0)
   {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
         if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
         datetime opened = (datetime)PositionGetInteger(POSITION_TIME);
         double hours = (double)(TimeCurrent() - opened) / 3600.0;
         if(hours >= InpStalePositionHours)
         {
            string a = StringFormat("[%s] ALERTA POSICION ESTANCADA: #%I64u lleva %.1f h abierta (umbral %d h).",
                                    _Symbol, ticket, hours, InpStalePositionHours);
            Print(a);
            Alert(a);
            CsvRow("ALERTA_ESTANCADA", ticket, "", 0, 0, 0, 0, 0, 0, 0, 0, a, 0);
         }
      }
   }
}

// Diagnóstico E0: lo que hay que saber del símbolo y la cuenta ANTES de calibrar un preset.
// Los specs se leen con SymbolInfo*, nunca se escriben fijos en el código.
void PrintDiagnosticE0()
{
   long marginMode = AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   string mm = (marginMode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING) ? "HEDGING" :
               (marginMode == ACCOUNT_MARGIN_MODE_RETAIL_NETTING  ? "NETTING" : "EXCHANGE");
   string acctType = (AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO) ? "DEMO" :
                     (AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_CONTEST ? "CONCURSO" : "REAL");

   PrintFormat("DIAGNOSTICO E0 | %s v%s | simbolo=%s | cuenta=%s %s | apalancamiento=1:%d | divisa=%s",
               EA_NAME, EA_VERSION, _Symbol, acctType, mm,
               (int)AccountInfoInteger(ACCOUNT_LEVERAGE), AccountInfoString(ACCOUNT_CURRENCY));
   PrintFormat("DIAGNOSTICO E0 | digits=%d point=%g | stops_level=%d pts freeze_level=%d pts | spread_actual=%d pts (%s por lote)",
               (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS), SymbolInfoDouble(_Symbol, SYMBOL_POINT),
               (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL), (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL),
               (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD),
               DoubleToString(SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * SymbolInfoDouble(_Symbol, SYMBOL_POINT) /
                              SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE) * SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE), 2));
   PrintFormat("DIAGNOSTICO E0 | tick_value=%.5f tick_size=%g contrato=%g | vol_min=%g vol_max=%g vol_step=%g | swap_long=%g swap_short=%g",
               SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE), SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE),
               SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE),
               SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP),
               SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG), SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT));
   PrintFormat("DIAGNOSTICO E0 | trade_mode=%s | filling_flags=%d | margen_inicial_por_lote=%g | hora_servidor=%s hora_local=%s",
               EnumToString((ENUM_SYMBOL_TRADE_MODE)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE)),
               (int)SymbolInfoInteger(_Symbol, SYMBOL_FILLING_MODE),
               SymbolInfoDouble(_Symbol, SYMBOL_MARGIN_INITIAL),
               TimeToString(TimeCurrent(), TIME_DATE | TIME_MINUTES), TimeToString(TimeLocal(), TIME_DATE | TIME_MINUTES));
   PrintFormat("DIAGNOSTICO E0 | inputs en puntos a calibrar con estos datos: ATR[%g,%g] spread_max=%g SL_min=%g BE=%g/%g trailing=%g/%g mejora_min=%g",
               InpATRMinPoints, InpATRMaxPoints, InpMaxSpreadPoints, InpMinSLPoints,
               InpBreakevenTriggerPoints, InpBreakevenLockPoints, InpTrailingStartPoints, InpTrailingStepPoints, InpMinSLImprovementPoints);

   if(marginMode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING && InpMaxPositionsPerSymbol > 1)
      Print("AVISO E0: la cuenta es NETTING y InpMaxPositionsPerSymbol > 1; en netting las posiciones del mismo símbolo se fusionan.");
}

//+------------------------------------------------------------------+
//|                                                                    |
//|  UTILIDADES GENÉRICAS                                             |
//|                                                                    |
//+------------------------------------------------------------------+

bool IsNewBar()
{
   datetime t[];
   ArraySetAsSeries(t, true);
   if(CopyTime(_Symbol, InpAnalysisTF, 0, 1, t) <= 0)
      return false;
   if(t[0] != g_lastBarTime)
   {
      g_lastBarTime = t[0];
      return true;
   }
   return false;
}

int TimeHourOf(datetime t)
{
   MqlDateTime s;
   TimeToStruct(t, s);
   return s.hour;
}

int TimeDayOfWeek(datetime t)
{
   MqlDateTime s;
   TimeToStruct(t, s);
   return s.day_of_week; // 0=Domingo ... 6=Sábado
}

void LogSkip(string reason)
{
   if(InpVerboseLogging)
      PrintFormat("[%s] Sin operar: %s", _Symbol, reason);
}
//+------------------------------------------------------------------+
