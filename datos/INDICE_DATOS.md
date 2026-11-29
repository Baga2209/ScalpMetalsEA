# ÍNDICE DE DATOS — ScalpMetalsEA

Históricos disponibles para este bot. Ningún experimento se corre sin su histórico registrado aquí.
Si el histórico lo usan varios bots, vive en `BOTS\_DATOS\<BROKER>\<SIMBOLO>\<TF>\` y aquí solo se referencia.

Nombre de archivo: `SIMBOLO_TF_AAAAMMDD-AAAAMMDD.csv`.
Un histórico con huecos, duplicados o cambio de símbolo se marca en la columna "Huecos / notas" y no se usa sin avisar.

| Archivo | Bróker | Símbolo | TF | Rango | Velas / ticks | Fecha de descarga | Huecos / notas |
|---|---|---|---|---|---|---|---|
| _(vacío)_ | | | | | | | |

## Necesidades para el experimento T1
- XAUUSD M5 del bróker elegido, mínimo 12 meses, con ticks reales para el Strategy Tester.
- XAUUSD M1 del mismo bróker y rango, para probar gestión en M1 si C1 falla.
- Fechas de NFP y CPI del rango, para los escenarios de peor caso.

La descarga se hace con el mercado abierto (domingo noche a viernes tarde, hora del bróker), por script MQL que vuelque a CSV, el paquete MetaTrader5 de Python o las velas con spread del conector Axi.
