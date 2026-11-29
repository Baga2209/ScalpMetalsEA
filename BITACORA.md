# BITÁCORA — ScalpMetalsEA

Orden cronológico. Cada entrada: qué se hizo, el número que lo sostiene y qué se decidió.
Las hipótesis llevan etiqueta (C1, C2…) y se cierran con número.

---

## 2026-09-01 — v1.00, versión inicial
- Se escribe el prototipo completo en un solo archivo: filtros de mercado, señal Bollinger+RSI, sizing por riesgo, candados de drawdown diario y global, break-even y trailing.
- Sin bróker, sin histórico, sin corridas.

## 2026-11-29 — Revisión contra el estándar y v1.01
Hallazgos sobre v1.00 que impedían el primer backtest según el estándar de los bots:

| # | Hallazgo | Gravedad | Resolución en v1.01 |
|---|---|---|---|
| 1 | `ManageOpenPositions()` se llamaba en cada tick y el trailing recalculaba el SL con el bid de cada tick → `ORDER_MODIFY` por tick | Rompe regla "nunca modificar órdenes por tick" | Gestión una vez por vela del TF de análisis + mejora mínima del SL (`InpMinSLImprovementPoints`). Contador diario `ModifyToday` en CSV y heartbeat |
| 2 | Sin CSV por operación | Rompe regla de registro | CSV por corrida en carpeta por versión, eventos OPEN/CLOSE/MODIFY/DIA/candados/heartbeat |
| 3 | Sin heartbeat | Rompe regla de sistemas 24 h | `OnTimer` cada minuto, latido cada `InpHeartbeatMinutes` por hora local; alertas de margen bajo y posición estancada |
| 4 | No validaba `SYMBOL_TRADE_STOPS_LEVEL` ni `FREEZE_LEVEL` | Riesgo de "invalid stops" | SL mínimo = max(stops, freeze) + spread + 1 pts, aplicado antes del sizing; abort si el spread se ensancha antes del envío; trailing nunca más cerca que el freeze |
| 5 | Candado global sin procedimiento de rearme | Operativo | `InpResetGlobalHalt` con aviso insistente para volverlo a `false` |
| 6 | Control de nueva vela después de los filtros: si el spread bloqueaba el primer tick, la señal se evaluaba a mitad de vela | Menor | `IsNewBar()` al inicio de `OnTick`; filtros y señal solo en el primer tick de vela |
| 7 | Sin regla "cierre externo = pausa" | Estándar Axi | `OnTradeTransaction` detecta `DEAL_REASON_CLIENT/MOBILE/WEB` y pausa hasta rearme |
| 8 | Sin diagnóstico del símbolo/cuenta | Calibración a ciegas | Bloque `DIAGNOSTICO E0` en el log al iniciar |

Decisión: v1.01 es la versión vigente. v1.00 se conserva como archivo sin tocar.
Estado de verificación: **escrita fuera de Windows, no compilada en MetaEditor, no corrida.** Primer pendiente: compilar.

### Hipótesis abiertas
- **C1 — Gestión por vela y por nivel vs. por tick.** Hipótesis: gestionar el SL una vez por vela M5 con mejora mínima de 30 pts reduce `ORDER_MODIFY` por día a un número manejable sin degradar la expectativa neta frente a la gestión por tick de v1.00. Medición: columna `modify_hoy` en las filas `DIA` del CSV y expectativa neta (tras spread y comisión) de ambas versiones sobre el mismo histórico y periodo. Criterio de cierre: si la expectativa neta de v1.01 no cae más del margen de ruido del tester respecto a v1.00, C1 se queda. Si cae de forma clara, se prueba gestión en M1 antes de volver a tocar la regla.
- **C2 — Señal solo en el primer tick de vela.** Hipótesis: evaluar filtros y señal una sola vez al abrir la vela no pierde entradas válidas de forma relevante frente a evaluar en el primer tick que pase los filtros. Medición: número de entradas y expectativa neta v1.00 vs v1.01 sobre el mismo periodo. Si v1.01 pierde más de una fracción pequeña de entradas por spread en la apertura de vela, se evalúa reintentar la señal en la siguiente vela cerrada, nunca a mitad de vela.

### Supuestos declarados y pendientes de calibrar (del código)
- ATR mínimo 50 y máximo 900 pts, spread máximo 200 pts, SL mínimo 80 pts, BE 60/5 pts, trailing 100/30 pts: valores orientativos. Un punto vale 0.01 USD/oz en bróker de 2 decimales y 0.001 en uno de 3. Se calibran con el E0 del bróker elegido y quedan en el preset, no en el código.
- Horario 08-11 y 13-16 hora servidor: asume servidor GMT+2/GMT+3. Verificar hora de servidor real.
- El filtro de noticias depende del calendario de MT5; en el tester puede no haber datos. El EA avisa y sigue.

### Experimento T1 (plantilla, pendiente de llenar antes de correr)
- Configuración: preset `<BROKER>_XAUUSD_M5_v1.01.set` (versión del preset: ___).
- Histórico: `datos/INDICE_DATOS.md` entrada ___ (bróker, rango, ticks reales).
- Periodo: ___ a ___. Debe incluir al menos: un gap de domingo, un NFP, un CPI, un lateral con latigazos.
- Criterio de éxito: ganancia/pérdida promedio > 1 con acierto > 50 %, expectativa neta positiva tras spread y comisión, DD máximo < ___ %, `modify_hoy` ≤ ___ en el peor día.
- Criterio de muerte: expectativa neta negativa en el periodo completo, o DD máximo ≥ ___ %, o cualquier `OPEN_ERR` por stops inválidos.
- Resultado: ___ (percentiles y peor caso, no promedios).
- Decisión: ___.

## 2026-11-29 — Revisión adversaria del código de riesgo y ejecución (v1.01)
Dos pasadas independientes: una propia y una de un agente adversario con el modelo más capaz, sobre `ScalpMetals_EA_v1.01.mq5`. Las líneas refieren a ese archivo. Supuesto de peor caso usado: cuenta 10 000 USD, oro a 2 decimales, SL mínimo 80 pts = 0,80 USD/oz → 1 % de riesgo = 1,25 lotes (notional ~50× el balance). Con SL de ATR típico los lotes son 0,14–0,42, pero el código permite el caso de 80 pts.

Verificación: "confirmado" = reproducido leyendo el código por ambas pasadas; "verificar en demo" = depende del comportamiento del bróker o de `Trade.mqh` y hay que probarlo con un cierre manual / una orden real en demo antes de darlo por cierto.

| # | Sev. | Líneas | Defecto | Escenario de fallo | Estado |
|---|---|---|---|---|---|
| 1 | CRÍTICA | 753-761, 304-316 | El candado diario no se enclava: recalcula `(dayStart-equity)/dayStart` en cada tick sin memoria | Con posición abierta el equity toca −5,0 % → paro; rebota a −4,9 % → en la siguiente vela vuelve a abrir; en un día de latigazos encadena varias entradas "después de parar" y la pérdida diaria realizada supera con mucho el 5 %. Sin alerta ni fila `HALT_DIARIO` porque `g_dailyHaltAlerted` sólo se rearma al cambiar de día | Confirmado (ambas pasadas) |
| 2 | CRÍTICA | 504-525 | No existe "plano en fin de semana" ni tiempo máximo de permanencia. `IsWeekEdgeBlocked` sólo bloquea aperturas nuevas | Posición abierta el viernes 19:55 con SL de 80 pts y 1,25 lotes pasa el fin de semana; gap dominical de 30 USD contra la posición → el SL se ejecuta 29 USD más allá: ≈3 750 USD, 37 % del balance en una operación "al 1 %". Un scalp M5 sin salida por tiempo puede quedarse días abierto atravesando NFP/CPI. `InpStalePositionHours` sólo alerta y está en 0 | Confirmado (ambas pasadas). Candado obligatorio del estándar ausente |
| 3 | ALTA | 848, 858-866 | Reintento tras `TRADE_RETCODE_TIMEOUT` reenvía el mismo volumen sin consultar posiciones/órdenes | TIMEOUT = "no sé si llegó", no "no se ejecutó". Primer envío tarda >3 s pero se ejecuta; el segundo también → 2,5 lotes, 2 % en un símbolo (+1 % de la otra instancia). Caso ligado: si el bróker devuelve `TRADE_RETCODE_PLACED` (ejecución diferida), `CTrade::Buy` puede devolver `true` y la línea 848 lo trata como error estructural: `OPEN_ERR` con la orden viva, y en la vela siguiente `CountEAPositions()` no la ve y envía otra | Confirmado el TIMEOUT. El caso PLACED: verificar en demo y en `Trade.mqh` del build |
| 4 | ALTA | 788-803, 1003-1019 | Con el candado global enclavado, `CloseAllEAPositions()` se llama en cada tick sin backoff | Si el bróker rechaza el cierre (TRADE_DISABLED, MARKET_CLOSED en borde de sesión, TOO_MANY_REQUESTS, requotes en cascada) se envían decenas de órdenes por segundo: la "cuenta hiperactiva" prohibida, justo en un drawdown del 12 % | Confirmado (ambas pasadas) |
| 5 | ALTA | 411-450 | La pausa por cierre externo se puede saltar | (a) Cierre desde el móvil con el terminal apagado: `OnTradeTransaction` no se dispara; al reiniciar hay 0 posiciones y opera sin pausa. (b) En algunos servidores el deal de salida de un cierre manual llega con magic 0 y la línea 411 lo descarta. (c) En netting una reversión manual es `DEAL_ENTRY_INOUT`, descartado en 415. (d) `DEAL_REASON_SO` (stop-out) no pausa ni enclava: tras un stop-out sigue abriendo | (a), (c), (d) confirmados. (b) verificar en demo con un cierre manual |
| 6 | MEDIA | 668-697, 836-838 | El riesgo realizado supera el 1 % de forma sistemática | SL calculado desde el precio previo al envío, no del de ejecución: con slippage tolerado de 20 pts y SL de 80, la pérdida crece 25 %. La comisión no entra en el sizing (~9 % del riesgo con 1,25 lotes). `InpMaxRiskPercentCap` acota el input, no el riesgo realizado. `NormalizeDouble(lots,2)` en 697 redondea hacia arriba con `lotStep=0.001` (0,1255 → 0,13, fuera de la escalera); con `lotStep=0` la división en 689 produce un valor inválido que se envía al bróker | Confirmado |
| 7 | MEDIA | 668-697, 1103-1126 | Sin comprobación de margen antes de entrar; sólo alerta cada 60 min | A 1:100, 1,25 lotes de oro consumen ~50 % del balance en margen; la instancia de plata puede llevar la cuenta al 100 % y un movimiento normal provoca stop-out antes del SL. "Corte por margen libre" es candado obligatorio del estándar | Confirmado |
| 8 | MEDIA | 215-217, 447, 739-741, 775 | Los enclavamientos pueden perderse si cae el terminal | Nunca se llama a `GlobalVariablesFlush()`; con corte de luz o cuelgue del VPS, `GlobalHalted=1` / `ExtPaused=1` vuelven a 0 al reiniciar. Además las GlobalVariables se borran tras 4 semanas sin acceso: un terminal apagado un mes vuelve sin candados y con `EquityPeak` reiniciado | Confirmado |
| 9 | MEDIA | 748-760 | Depósitos y retiros rompen ambos drawdowns | Un retiro del 10 % dispara el candado global falso (rearme manual); un depósito intradía enmascara pérdidas reales. Ni `DayStartBalance` ni `EquityPeak` se ajustan por deals `DEAL_TYPE_BALANCE` | Confirmado |
| 10 | MEDIA | 173-175, 1192-1203 | El primer tick tras cualquier (re)inicio evalúa la señal a mitad de vela | `g_lastBarTime=0` hace que `IsNewBar()` devuelva `true` en el primer tick tras adjuntar, cambiar inputs, reconectar o aplicar el rearme (dos reinicios seguidos). Contradice "sólo en el primer tick de vela": tras un rearme a las 10:04 entra con la señal de la vela 09:55 a precio de mitad de vela | Confirmado. Arreglo trivial: inicializar con `iTime(_Symbol, InpAnalysisTF, 0)` en `OnInit` |
| 11 | MEDIA | 812-882, 984-998 | Sin cortacircuito ante errores repetidos | Un `INVALID_STOPS` o `INVALID_VOLUME` estructural (preset mal calibrado) se reintenta cada vela: hasta 288 `OrderSend` rechazados al día por instancia, más 288 `PositionModify` rechazados si el TP está dentro del freeze level (972 sólo comprueba la distancia del SL) | Confirmado |
| 12 | BAJA | 209 | Login casteado a `int` con `%d` | Logins de 10 dígitos se truncan a negativo; determinista por cuenta, pero dos cuentas pueden colisionar y el nombre queda ilegible | Confirmado |
| 13 | BAJA | 812-882 | El envío no vuelve a comprobar `InpMaxSpreadPoints` | Con stops level 0 el spread puede pasar de 20 a 79 pts entre el filtro y el envío y la orden sale igual | Confirmado |
| 14 | BAJA | 1100-1108 | `Heartbeat()` llama a `IsGlobalDrawdownExceeded()`, que tiene efectos secundarios | Desde `OnTimer` puede enclavar `GlobalHalted=1` sin que `HandleGlobalHalt()` cierre nada hasta el siguiente tick, que con mercado cerrado puede ser días después | Confirmado |
| 15 | BAJA | 726-745, 986-987 | Estado compartido con huecos de registro | Sólo la instancia que detecta el cambio de día escribe la fila `DIA`; `ModifyToday` es por cuenta (oro+plata), no por símbolo, y el incremento lectura-escritura entre dos hilos puede perder cuentas | Confirmado |
| 16 | BAJA | 283-294 | Carrera entre instancias al enclavar el global | Plata enclava mientras oro ya pasó la comprobación en su tick: oro abre y la cierra en el tick siguiente | Confirmado, coste menor |
| 17 | BAJA | 46 | `#property strict` es de MQL4 | Si MetaEditor lo marca como aviso, quitarlo para cumplir "0 avisos" | Verificar al compilar |
| 18 | BAJA | 316, LEEME | El peor caso del candado diario no está declarado | Con el diario enclavado las posiciones siguen abiertas: la pérdida diaria máxima real es 5 % + hasta 1 SL por instancia + deslizamiento, no 5 % | Documentar |

### Lo que se intentó romper y resistió
- Dirección de SL/TP en BUY y SELL; sumar el spread al mínimo del bróker es correcto.
- Break-even y trailing nunca mueven el SL en contra; `currentSL==0` bien tratado en ambos lados; distancia a stops/freeze medida contra Bid (compra) y Ask (venta).
- Sizing con `tickSize != point` correcto. Lote mínimo: se abstiene en vez de forzar; techos de lote aplicados.
- Señal sobre vela cerrada sin look-ahead; ambigüedad → abstención.
- Doble entrada en la misma vela por la ruta normal (salvo el hallazgo 3).
- Cambio de día con dos instancias: no se reinicia dos veces.
- Filtro de deals por símbolo+magic: deals de la otra instancia y cierres propios, SL y TP no disparan la pausa.
- Firmas de API: no se encontró nada que impida compilar. El veredicto definitivo sigue siendo el de MetaEditor.

### Decisión
v1.01 **no pasa** a Strategy Tester. Antes del primer backtest se hace **v1.02** con, como mínimo, los hallazgos 1, 2, 3, 4, 5(a)(c)(d), 10 y 14 (los que afectan al peor caso o a la actividad hacia el bróker). Los hallazgos 6, 7, 8, 9, 11 también entran en v1.02 porque son candados del estándar o afectan al riesgo realizado. 12, 13, 15, 16, 17 pueden ir en v1.02 o v1.03 y constan aquí como riesgo conocido. 5(b) y 3-PLACED se verifican en demo del bróker elegido y se anotan aquí con el resultado.

Nuevo candado a declarar en v1.02 que no estaba en la lista original: cierre forzoso de todas las posiciones del EA antes del cierre semanal (hora configurable, leída contra `SymbolInfoSessionTrade`) y cierre forzoso por tiempo máximo de permanencia en velas. Ambos no desactivables.
