# ScalpMetalsEA — ESTADO (CERRADO)

Última actualización: 29/11/2026

## Qué es

EA de MT5 para XAUUSD/XAGUSD. Reversión a la media con Bandas de Bollinger y RSI en M5, filtros de horario, spread, volatilidad y noticias, y cortes por drawdown diario (5 %) y global (12 %).

## Estado actual

CERRADO el 29/11/2026 por decisión de Antonio. Sin evidencia de ventaja. Nunca corrió en demo ni en real. Semáforo: gris.

## Bitácora

- 27/11/2026: grafo de conocimiento del código en `graphify-out/` (38 nodos, 87 relaciones).
- 27/11/2026: arreglo de depósitos y retiros. Antes un retiro se leía como drawdown y podía activar el paro global permanente. Ahora se detectan en el historial y se ajustan el pico de equity y el balance de inicio de día. Sin compilar.
- 29/11/2026: backtest con 12 meses de velas M1 de Axi. La señal sola no gana (41.3 % contra 43.5 % necesario). El resultado del EA completo depende del trailing dentro del minuto y va de −0.3 % a +12 % anual según el supuesto. Detalle en `backtest/RESULTADOS.md`.
- 29/11/2026: CERRADO. Antonio decide cerrarlo con el backtest sobre velas M1, sin correr el Strategy Tester con ticks reales. Motivo: la señal sola no gana y el defecto es de diseño (trailing en puntos fijos contra stop por ATR). No se ajustaron parámetros.

## Pendiente al momento del cierre (ya no aplica)

1. Antonio: compilar `ScalpMetals_EA.mq5` en MetaEditor y pasar errores o advertencias si salen.
2. Antonio: Strategy Tester de MT5 con ticks reales de Axi, 05/12/2025 a 27/11/2026, parámetros por defecto. Es la prueba que decide.
3. Probar el arreglo de retiros en demo: hacer un movimiento de balance y confirmar la línea "Depósito/retiro detectado".
4. Si alguna cuenta ya tiene `GlobalHalted` en 1, borrarla a mano en MT5 (F3).

## Observaciones sin atender

- Los cortes de drawdown son por cuenta: operaciones manuales u otros bots en el mismo login los mueven.
- Una pérdida flotante que viene de ayer consume el límite diario desde el primer tick.
- Break-even (60 puntos) y trailing (100 y 30 puntos) están en puntos fijos mientras el stop va por ATR (unos 600 puntos). Por eso gana poco muchas veces y pierde mucho pocas.
- Los rangos de ATR, spread y horario del EA son supuestos de partida, no calibrados para Axi.

## Cierre

- El arreglo de depósitos y retiros queda en el código sin compilar ni probar. Si algún día se reutiliza el módulo de drawdown en otro bot, hay que compilarlo y probarlo primero.
- Si alguna cuenta tiene variables globales `ScalpMetalsEA_<login>_...` en MT5, se pueden borrar con F3.
- Falta archivar la copia local: mover la carpeta ScalpMetalsEA de la PC a `BOTS\ARCHIVO_ESTRATEGIAS\2026-11_ScalpMetalsEA_cerrado` y agregarla al índice de CEREBRO y al LEEME de ARCHIVO_ESTRATEGIAS. Desde la nube no hay acceso a la PC.

## Dónde está

Repositorio `Baga2209/ScalpMetalsEA`, rama `claude/graphify-install-rwgr6i`.
