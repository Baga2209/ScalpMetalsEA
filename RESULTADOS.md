# Registro de corridas: ScalpMetals EA

Responsable: Antonio Basilio
Cuenta de pruebas: demo Axi 10078242 (MT5), XAUUSD
Actualizado: 29/11/2026

## Corridas hechas (probador de MT5, depósito 100,000 USD)

| Corrida | Cambio frente a los valores por defecto | Resultado | Notas |
|---|---|---|---|
| R0 | Ninguno | Curva a la baja, se detuvo por el paro global (12%) | Solo gráfico, sin tabla de resultados |
| R1 | Break-even desactivado | Igual que R0, se detuvo por el paro global | Solo gráfico, sin tabla de resultados |
| R3 | Break-even y trailing desactivados | Neto −11,528.72, factor de beneficio 0.49, se detuvo por el paro global | Tabla completa abajo |

## Detalle de R3

| Dato | Valor |
|---|---|
| Calidad del historial | 11% |
| Barras / ticks | 2,612,624 / 400,213,817 |
| Operaciones | 42 |
| Win rate | 28.57% (12 ganadoras, 30 perdedoras) |
| Largas | 9 operaciones, 11.11% rentables |
| Cortas | 33 operaciones, 33.33% rentables |
| Ganancia bruta / pérdida bruta | 11,147.25 / −22,675.97 |
| Ganancia media / pérdida media | 928.94 / −755.87 (relación 1.23) |
| Mayor ganancia / mayor pérdida | 1,264.92 / −1,144.95 |
| Expectativa por operación | −274.49 |
| Ratio de Sharpe | −0.96 |
| Reducción máxima del balance | 11,528.72 (11.53%) |
| Reducción máxima de la equidad | 12,067.44 (12.00%) |
| Peor racha de pérdidas | 6 (−4,330.68) |
| Tiempo medio en posición | 0:30:24 (mínimo 0:00:29, máximo 3:00:43) |

## Lectura

- El win rate de equilibrio con esa relación de 1.23 es 44.8%. El real fue 28.6%.
- La corrida no es concluyente: la calidad del historial fue de 11% y solo hubo 42 operaciones (el plan exige al menos 200). La mayoría de las entradas cayó en un solo mes porque el EA se detuvo por el paro global.
- Quitar el break-even y el trailing no cambió el resultado de fondo.

## Datos de Axi (lectura, 29/11/2026)

- Spread de XAUUSD: 0.16 (16 puntos), muy por debajo del máximo de 200 del EA.
- Con el SL mínimo de 80 puntos, el spread equivale a unos 0.2R por operación.

## Pendiente

1. Descargar el historial de ticks de XAUUSD del último año y comprobar que la calidad pase de 90%.
2. Repetir R3 con periodo 2025.11.29 a 2026.11.29, break-even y trailing en false y el paro global en 40 (solo en el probador) para obtener 200 operaciones o más.
3. Si el factor de beneficio sigue por debajo de 1 con datos buenos: probar M15, solo sesión de Londres, solo solapamiento y la señal invertida.
4. Calibrar el rango de ATR con las velas M5 reales de Axi.
