# ScalpMetals EA

Asesor experto (EA) de scalping para MetaTrader 5, pensado para XAUUSD y XAGUSD.

Autor: Antonio Basilio

## Estado

| Concepto | Situación |
|---|---|
| Versión | 1.00 |
| Compilado en MetaEditor | Pendiente |
| Backtest | Pendiente (ver `BACKTEST_PLAN.md`) |
| Demo | Pendiente |
| Cuenta real | No autorizado hasta cerrar las fases anteriores |

No hay resultados de prueba. Ninguna cifra de rendimiento de este documento es un dato medido.

## Estrategia

Reversión a la media sobre M5 (configurable):

- Compra: la vela cerrada toca la banda inferior de Bollinger (20, 2.0), el RSI(14) está en 30 o menos y la vela es alcista y cierra por encima de la banda.
- Venta: caso espejo con la banda superior y RSI en 70 o más.
- La señal se evalúa una sola vez por vela cerrada.
- Una posición abierta como máximo por símbolo.

## Filtros que bloquean entradas

1. Horario del servidor: 08-11 y 13-16 por defecto.
2. Rollover diario (22-23 h servidor).
3. Apertura del lunes (hasta la 1 h) y cierre del viernes (desde las 20 h).
4. Spread máximo (200 puntos por defecto).
5. ATR fuera del rango 50-900 puntos.
6. Noticias de alto impacto de USD, 15 minutos antes y después, con el calendario nativo de MT5.

## Gestión de riesgo

- Riesgo por operación: 1% del balance, con techo de 2%.
- SL: 1.2 veces el ATR, con mínimo de 80 puntos.
- TP: 1.3 veces el SL.
- Lote máximo: 5.0.
- Break-even a los 60 puntos de ganancia, con 5 puntos asegurados.
- Trailing desde los 100 puntos, con paso de 30.
- Paro diario por pérdida de 5% y paro global por 12% desde el pico de equity (cierra posiciones si `InpCloseAllOnGlobalLimit` está activo).

## Archivos

| Archivo | Contenido |
|---|---|
| `ScalpMetals_EA.mq5` | Código fuente del EA |
| `BACKTEST_PLAN.md` | Plan de validación: compilación, backtest, optimización y demo |
| `README.md` | Este documento |

## Instalación

1. Copia `ScalpMetals_EA.mq5` a `MQL5/Experts/` desde MetaTrader 5 (Archivo, Abrir carpeta de datos).
2. Ábrelo en MetaEditor y compila con F7. Debe terminar con 0 errores.
3. Adjúntalo a un gráfico de XAUUSD o XAGUSD en M5.
4. Activa el trading algorítmico.

El `.ex5` compilado no se versiona (está en `.gitignore`).

## Antes de operar

- Verifica la hora del servidor del bróker y ajusta las ventanas de sesión. Los valores por defecto son un supuesto.
- Calibra el rango de ATR y el spread máximo con datos reales del símbolo. El propio código los declara como supuestos.
- Usa un Magic Number distinto por símbolo e instancia.
- El filtro de noticias depende de que el calendario de MT5 esté sincronizado. Si no devuelve eventos, el EA sigue operando sin ese filtro.
- Una cuenta real solo se opera con los límites firmados para esa cuenta, siempre con stop.

## Riesgos conocidos a validar

- El break-even (60 puntos) y el trailing (100 puntos, paso 30) son cortos frente al SL y al TP. Pueden recortar las ganancias y dejar la relación real beneficio/riesgo por debajo de 1.3. El backtest debe medirlo.
- Spread y slippage restan por operación. Con TP de 1.3R, el costo pesa más que en estrategias de objetivo amplio.
- Una sola ventana de pruebas no basta: la estrategia se debe probar en tendencia, rango y alta volatilidad.

## Aviso

El trading apalancado de metales conlleva riesgo real de pérdida de capital. Los resultados de backtest no garantizan resultados futuros.
