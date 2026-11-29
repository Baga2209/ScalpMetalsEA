# ScalpMetalsEA — LEEME

EA de scalping en MetaTrader 5 para metales (XAUUSD primero; XAGUSD después, con su propio preset).
Esto es ingeniería y medición, no asesoría financiera. El trading apalancado conlleva riesgo real de pérdida.

## Qué hace

Reversión a la media en el timeframe de análisis (M5 por defecto):

1. La vela cerrada toca o rebasa la banda exterior de Bollinger (20, 2.0).
2. El RSI (14) de esa vela está en extremo (≤ 30 compra, ≥ 70 venta).
3. Opcional: la vela cierra de vuelta dentro de la banda y en la dirección de la reversión (vela de rechazo).
4. Entra a mercado con SL = ATR × multiplicador (mínimo configurable y nunca por debajo de stops/freeze level + spread) y TP = SL × ratio.
5. Lote calculado para arriesgar un % del balance, con techo absoluto de % y de lotes.

Solo se evalúa sobre velas cerradas (índice 1) y una sola vez por vela.

## Linaje de la estrategia

**Estado: TEORÍA.** La combinación Bollinger + RSI en extremo + vela de rechazo es una familia clásica de reversión a la media, muy difundida en libros y foros, pero este EA no sale de ningún trader identificado que la opere en real con resultados verificables. Hasta que se documente un linaje con práctica real detrás (quién, dónde, con qué cifras), se trata como hipótesis a validar, no como sistema probado. La ficha de investigación va en `investigacion/` cuando exista.

## Candados (declarados desde el prototipo)

| Candado | Input | Estado por defecto |
|---|---|---|
| Pérdida diaria máxima (% del balance al inicio del día) | `InpMaxDailyDrawdownPercent` | 5 %, detiene entradas hasta el día siguiente. **v1.01: no enclava y las posiciones siguen abiertas, así que el peor caso real es 5 % + 1 SL por instancia + deslizamiento (hallazgo 1 y 18 de la bitácora)** |
| Pérdida desde el pico de equity | `InpMaxGlobalDrawdownPercent` | 12 %, detiene el EA hasta rearme manual |
| Cierre de posiciones al tocar el candado global | `InpCloseAllOnGlobalLimit` | activado |
| Riesgo por operación con techo absoluto | `InpRiskPercentPerTrade` / `InpMaxRiskPercentCap` | 1 % / 2 % |
| Lote absoluto máximo | `InpMaxLotSize` | 5.0 |
| Spread máximo | `InpMaxSpreadPoints` | 200 pts (sin calibrar) |
| Ventanas horarias, rollover, apertura semanal, cierre de viernes | grupo de horario | activados |
| Bloqueo por noticias de alto impacto (calendario MT5) | `InpUseEconomicCalendar` | activado; si no hay datos de calendario, avisa y sigue |
| Cierre externo = pausa | `InpPauseOnExternalClose` | activado; rearme manual |
| Heartbeat con alerta de margen bajo y posición estancada | `InpHeartbeatMinutes`, `InpMinMarginLevelPct`, `InpStalePositionHours` | 60 min, 300 %, desactivada |

Los candados de drawdown y la pausa externa viven en variables globales del terminal con prefijo por cuenta, así que dos instancias (XAUUSD y XAGUSD) en la misma cuenta comparten el mismo estado. El candado global y la pausa externa se rearman poniendo `InpResetGlobalHalt=true`, aplicando, y volviéndolo a `false` (si se deja en `true`, cada reinicio del EA rearma los candados).

## Reglas de código de este bot

- El `.mq5` no se toca por símbolo ni por bróker: un par o un bróker nuevo es un **preset nuevo** en `presets/`.
- Versión nueva = archivo nuevo con su número. `ScalpMetals_EA.mq5` es la v1.00 original y se conserva tal cual; la vigente es `ScalpMetals_EA_v1.01.mq5`.
- **Nunca se modifican órdenes por tick.** La gestión (break-even, trailing) se evalúa una vez por vela del timeframe de análisis y solo envía `ORDER_MODIFY` si el SL mejora al menos `InpMinSLImprovementPoints`. El número de modificaciones por día se registra en el CSV (`modify_hoy`) y en el heartbeat; cada versión se mide contra ese número.
- Los specs del símbolo (dígitos, stops level, tick value, volúmenes, swaps) se leen con `SymbolInfo*` y se imprimen como **diagnóstico E0** en el log al iniciar. Nunca se escriben fijos.
- Nunca números de cuenta, contraseñas ni credenciales en código, CSV o documentos. El login solo se usa dentro del terminal como prefijo de variables globales.

## Historial de versiones

### v1.00 (2026-09-01)
Prototipo completo: filtros de mercado, señal, sizing, candados de drawdown, break-even y trailing. Modificaba órdenes en cada tick, sin CSV, sin heartbeat, sin validación de stops level, sin rearme documentado.

### v1.01 (2026-11-29)
Cambios para cumplir el estándar antes del primer backtest. No cambia la lógica de señal ni los defaults de riesgo.

- Gestión de posiciones por cierre de vela y por nivel (mejora mínima del SL). Contador diario de `ORDER_MODIFY`.
- El control de nueva vela se evalúa antes de los filtros: la señal solo se evalúa en el primer tick de cada vela (en v1.00, un filtro que bloqueaba el primer tick hacía que la señal se evaluara más tarde dentro de la misma vela).
- Registro CSV por operación y por día, un archivo por corrida, carpeta por versión.
- Heartbeat por temporizador (hora local, de modo que late aunque el mercado esté cerrado) con alertas de margen bajo y posición estancada.
- SL mínimo ajustado a stops/freeze level + spread **antes** de calcular el lote; si el spread se ensancha entre el cálculo y el envío, se aborta la entrada (no se agranda el SL con el lote ya dimensionado). Trailing nunca más cerca que el freeze level.
- Pausa persistente cuando una posición del EA se cierra desde cliente, móvil o web.
- Input de rearme explícito del candado global y la pausa externa.
- Diagnóstico E0 en el log al iniciar.

Comportamiento esperado que hay que medir, no suponer: al gestionar por vela, el trailing reacciona con hasta 5 minutos de retraso en M5. Hipótesis C1 en `BITACORA.md`.

## CSV

Ruta: `<Datos>\Common\Files\ScalpMetalsEA\v1.01\<SIMBOLO>_M<magic>_<AAAAMMDD_HHMMSS>.csv` (con `InpCsvInCommonFolder=false`, en `MQL5\Files\...`; en el Strategy Tester, en la carpeta del agente). Separador `;`.

Columnas: `evento; hora_servidor; simbolo; ticket; tipo; lotes; precio; sl; tp; atr_pts; spread_pts; balance; equity; beneficio; swap; comision; motivo; retcode; modify_hoy; version`.

Eventos: `INIT`, `DEINIT`, `OPEN`, `OPEN_ERR`, `OPEN_ABORT`, `CLOSE` (con beneficio, swap, comisión y motivo `DEAL_REASON_*`), `MODIFY`, `MODIFY_ERR`, `DIA` (cierre de día: neto del día en `beneficio`, `modify_hoy` = ORDER_MODIFY del día), `HALT_DIARIO`, `HALT_GLOBAL`, `PAUSA_EXTERNA`, `HEARTBEAT`, `ALERTA_MARGEN`, `ALERTA_ESTANCADA`.

Para conciliar con el bróker: `CLOSE.ticket` es el `POSITION_ID`, igual al ticket de la orden de apertura en cuentas hedging.

## Cómo compilar e instalar

1. Copiar `ScalpMetals_EA_v1.01.mq5` a `<Datos>\MQL5\Experts\ScalpMetalsEA\`.
2. Compilar en MetaEditor (F7). Debe compilar sin errores ni avisos. **Esta versión aún no se ha compilado en MetaEditor** (se escribió fuera de Windows); el primer paso en la PC de los bots es compilar y corregir lo que marque.
3. Cargar el preset de `presets/` que corresponda al bróker y símbolo. Antes de cargar un preset: cerrar el terminal, poner el preset y luego lanzar el `.bat`; si no, MT5 lo sobrescribe con lo que tenía en memoria.
4. Verificar en el log el bloque `DIAGNOSTICO E0` y calibrar los inputs en puntos con esos datos antes de cualquier corrida.

## Niveles de prueba

Investigación (Strategy Tester con ticks reales) → demo de exploración → demo de evaluación, con configuración, periodo, criterio de éxito y criterio de muerte escritos en `BITACORA.md` antes de correr. Nada pasa a real sin el expediente de las instrucciones del proyecto TRADING.

## Estructura de la carpeta

```
ScalpMetals_EA.mq5          v1.00 original (no tocar)
ScalpMetals_EA_v1.01.mq5    versión vigente
LEEME.md                    este archivo
ESTADO.md                   estado vigente: fase, bróker, cuenta, preset, pendientes
BITACORA.md                 registro cronológico e hipótesis
presets/                    un .set por bróker y símbolo
datos/INDICE_DATOS.md       históricos disponibles y sus huecos
PAPELERA/                   descartes (no borrar, mover aquí)
```
