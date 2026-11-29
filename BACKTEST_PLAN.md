# Plan de backtest: ScalpMetals EA

Responsable: Antonio Basilio
Instrumentos: XAUUSD primero, XAGUSD después
Cuenta de referencia: 100,000 USD

El objetivo es decidir con datos si el EA tiene ventaja real después de costos. Ningún paso se salta, y el criterio de cada fase se cumple antes de pasar a la siguiente.

## Fase 0. Compilación y revisión

- [ ] Compilar en MetaEditor con 0 errores.
- [ ] Anotar la versión de MT5 y el build usados.
- [ ] Confirmar la hora del servidor de Axi y su GMT offset (con y sin horario de verano). Ajustar las horas de sesión.
- [ ] Anotar spread típico y máximo observados de XAUUSD en las horas de sesión.

Criterio: compila limpio y las sesiones corresponden a Londres 08-11 y solapamiento Londres/NY 13-16.

## Fase 1. Datos

- Historial: mínimo 12 meses, ideal 24 (cubre rango, tendencia y eventos de alta volatilidad).
- Modelo de ticks: "Cada tick basado en ticks reales" con el historial del bróker.
- Spread: real del historial. Si el tester pide un valor fijo, usar el spread medio de sesión y repetir con un valor 50% mayor.
- Noticias: el calendario del tester puede no estar disponible. Si no lo está, anotar la limitación y repetir con una lista manual de fechas de alto impacto bloqueadas.
- Depósito 100,000 USD, apalancamiento igual al de la cuenta real, divisa USD.

## Fase 2. Backtest base (parámetros por defecto)

Una sola corrida, sin optimizar. Es la referencia.

Métricas a registrar:

| Métrica | Valor |
|---|---|
| Número de operaciones | |
| Win rate | |
| Relación media ganancia/pérdida | |
| Factor de beneficio | |
| Expectativa por operación (USD y R) | |
| Beneficio neto total | |
| Beneficio mensual medio y desviación | |
| Meses negativos | |
| Drawdown máximo (balance y equity) | |
| Racha máxima de pérdidas | |
| Operaciones por mes | |
| Costo total de spread y comisión | |

Criterios mínimos para continuar:

- Al menos 200 operaciones (con menos, el resultado no es concluyente).
- Factor de beneficio de 1.3 o más después de costos.
- Drawdown máximo de equity por debajo de 8% (el paro global está en 12%).
- Expectativa positiva con spread +50%.

Si no cumple, no se optimiza para forzar el resultado: se revisa la hipótesis de la estrategia.

## Fase 3. Sensibilidad (no optimización a ciegas)

Variar un parámetro a la vez, manteniendo el resto en el valor base. La ventaja debe sostenerse en un rango de valores, no en un solo punto.

| Parámetro | Rango a probar |
|---|---|
| `InpAnalysisTF` | M1, M5, M15 |
| `InpBBDeviation` | 1.8, 2.0, 2.2, 2.5 |
| `InpRSIOversold` / `Overbought` | 25/75, 30/70, 35/65 |
| `InpSL_ATR_Multiplier` | 1.0, 1.2, 1.5, 2.0 |
| `InpRiskRewardRatio` | 1.0, 1.3, 1.6, 2.0 |
| `InpUseBreakeven` / `InpUseTrailingStop` | activado y desactivado (por separado) |
| `InpBreakevenTriggerPoints` | 60, 100, 150 |
| `InpTrailingStartPoints` | 100, 150, 250 |
| `InpATRMinPoints` / `InpATRMaxPoints` | rangos calibrados con el ATR real de M5 |
| Ventanas de sesión | solo Londres, solo solapamiento, ambas |
| `InpMaxSpreadPoints` | 40, 80, 120, 200 |

Punto específico a medir: si el break-even y el trailing actuales recortan la relación real beneficio/riesgo por debajo de 1.3, el win rate de equilibrio sube por encima de 43.5%.

## Fase 4. Validación fuera de muestra

- Dividir el historial: 70% para elegir parámetros, 30% reservado sin tocar.
- Optimización permitida solo en el 70%, con la configuración elegida fijada antes de mirar el 30%.
- Alternativa: walk-forward con ventanas de 3 meses de entrenamiento y 1 mes de prueba.

Criterio: el factor de beneficio fuera de muestra se mantiene en al menos 70% del valor dentro de muestra.

## Fase 5. Pruebas de estrés

- Spread +100% y slippage doble.
- Meses de alta volatilidad (decisiones de la Fed, NFP, eventos geopolíticos).
- Simular 5 pérdidas seguidas al inicio del día y comprobar que el paro diario (5%) actúa.
- Reinicio del terminal con posición abierta: confirmar que el seguimiento de equity persiste (GlobalVariable).
- Repetir con XAGUSD con su propio Magic Number y calibración de ATR.

## Fase 6. Demo

- Duración: 4 a 8 semanas, en cuenta demo de Axi con el mismo tipo de cuenta que la real.
- Comparar semanalmente con el backtest del mismo periodo: número de operaciones, spread real pagado, deslizamiento y resultado.
- Revisar el log con `InpVerboseLogging` activo para ver por qué no opera en cada caso.

Criterio: resultados dentro de lo esperado por el backtest y sin errores de ejecución.

## Fase 7. Decisión

Con las fases cerradas se redacta una hoja de decisión con:

- Parámetros finales y su sensibilidad.
- Beneficio mensual medio real del backtest y de la demo, y drawdown máximo.
- Riesgo por operación y límites propuestos para la cuenta.

La cuenta real solo se opera con los topes y la firma de Antonio Basilio, siempre con stop.

## Registro de corridas

| Fecha | Fase | Símbolo | Periodo | Parámetros cambiados | Operaciones | PF | Neto | DD máx | Notas |
|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | |
