# ScalpMetalsEA — ESTADO

Última actualización: 29/11/2026

## Qué es

EA de MT5 para XAUUSD/XAGUSD. Reversión a la media con Bandas de Bollinger y RSI en M5, filtros de horario, spread, volatilidad y noticias, y cortes por drawdown diario (5 %) y global (12 %).

## Estado actual

Sin evidencia de ventaja. No está en demo ni en real. Semáforo: amarillo.

## Bitácora

- 27/11/2026: grafo de conocimiento del código en `graphify-out/` (38 nodos, 87 relaciones).
- 27/11/2026: arreglo de depósitos y retiros. Antes un retiro se leía como drawdown y podía activar el paro global permanente. Ahora se detectan en el historial y se ajustan el pico de equity y el balance de inicio de día. Sin compilar.
- 29/11/2026: backtest con 12 meses de velas M1 de Axi. La señal sola no gana (41.3 % contra 43.5 % necesario). El resultado del EA completo depende del trailing dentro del minuto y va de −0.3 % a +12 % anual según el supuesto. Detalle en `backtest/RESULTADOS.md`.

## Pendiente

1. Antonio: compilar `ScalpMetals_EA.mq5` en MetaEditor y pasar errores o advertencias si salen.
2. Antonio: Strategy Tester de MT5 con ticks reales de Axi, 05/12/2025 a 27/11/2026, parámetros por defecto. Es la prueba que decide.
3. Probar el arreglo de retiros en demo: hacer un movimiento de balance y confirmar la línea "Depósito/retiro detectado".
4. Si alguna cuenta ya tiene `GlobalHalted` en 1, borrarla a mano en MT5 (F3).

## Observaciones sin atender

- Los cortes de drawdown son por cuenta: operaciones manuales u otros bots en el mismo login los mueven.
- Una pérdida flotante que viene de ayer consume el límite diario desde el primer tick.
- Break-even (60 puntos) y trailing (100 y 30 puntos) están en puntos fijos mientras el stop va por ATR (unos 600 puntos). Por eso gana poco muchas veces y pierde mucho pocas.
- Los rangos de ATR, spread y horario del EA son supuestos de partida, no calibrados para Axi.

## Dónde está

Repositorio `Baga2209/ScalpMetalsEA`, rama `claude/graphify-install-rwgr6i`.
