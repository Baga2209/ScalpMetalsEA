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
