# ScalpMetals_EA — backtest con velas de Axi

Fecha: 29/11/2026

## Veredicto

No hay evidencia de que la estrategia gane. No pasa a demo vigilada ni a real con estos datos.
La única prueba que puede decidirlo es el Strategy Tester de MT5 con "Cada tick basado en ticks reales" sobre la cuenta de Axi.

## Datos y método

- XAUUSD, velas M1 de Axi (demo MT5), 05/12/2025 a 27/11/2026: 347,003 velas.
- Punto 0.01 (oro de Axi con 2 decimales). Spread tomado de cada vela (mediana 16 puntos).
- Parámetros por defecto del EA, sin tocar nada. Riesgo 1 % por operación, saldo inicial 10,000.
- Hora de servidor reconstruida como Nueva York + 7 horas.
- Simulador propio en Python (`engine.py`), no MetaTrader. Dentro de cada vela M1 el precio se recorre en línea recta por apertura, extremo, extremo y cierre.
- No se simuló el filtro de noticias (el calendario de MT5 no se puede reproducir fuera del terminal).

## Resultados (12 meses)

| Variante | Ops | Gana | R medio | Factor | Neto | Caída máx. |
|---|---|---|---|---|---|---|
| EA tal cual, camino adverso | 77 | 90.9 % | +0.155 | 2.61 | +12.0 % | 2.5 % |
| EA tal cual, camino favorable | 78 | 91.0 % | +0.141 | 2.51 | +11.1 % | 2.5 % |
| EA tal cual, trailing pesimista | 78 | 91.0 % | −0.003 | 0.95 | −0.3 % | 3.6 % |
| Señal sola (sin break-even ni trailing) | 75 | 41.3 % | −0.049 | 0.91 | −4.0 % | 14.2 % |
| Señal sola, sin filtro de horario | 273 | 44.0 % | +0.011 | 1.01 | +1.2 % | 15.7 % |

"Trailing pesimista" supone que al activarse el trailing (+100 puntos) la operación sale de inmediato en +70 puntos, que es el piso que el trailing garantiza.

Control al azar (8 semillas, unas 198 operaciones cada una, mismas salidas del EA):

| Salidas | Gana | R medio |
|---|---|---|
| EA tal cual | 84.9 % | +0.058 (de +0.004 a +0.129) |
| Trailing pesimista | 84.4 % | −0.069 |
| Sin break-even ni trailing | 46.6 % | +0.073 |

## Lectura

1. La señal de entrada no muestra ventaja. Con relación 1.3 hace falta ganar 43.5 % para empatar; la señal sola gana 41.3 % (75 ops) y 44.0 % sin filtro de horario (273 ops).
2. Todo el resultado positivo viene del trailing, y esa parte no se puede medir con velas M1. El trailing arranca en +1.00 USD y sigue a 0.30 USD; la vela M1 de oro mide 1.90 USD de mediana. 33 de 77 operaciones abren y cierran dentro del mismo minuto.
3. El rango honesto del EA tal cual va de −0.3 % a +12 % al año. Entradas al azar con las mismas salidas también "ganan" 85 % de las veces en el simulador, lo que confirma que el modelo de recorrido dentro de la vela infla el resultado.
4. La ganancia media es 1.74 USD por onza y la pérdida media 6.07 USD. El sistema necesita ganar más de 78 % de las veces solo para empatar.
5. Muestra chica: 77 operaciones en un año, unas 6.5 al mes. La diferencia contra el control al azar es de 0.097 R, cerca de 2 desviaciones; no alcanza para afirmar nada.
6. El control al azar sin trailing dio +0.073 R cuando debería dar cerca de cero o negativo. Puede ser azar (2.4 desviaciones) o un sesgo del simulador. Se toma como margen de error del método: ±0.07 R.

## Cierre

Cerrado el 29/11/2026 por decisión de Antonio con este resultado, sin correr la prueba de ticks reales.

## Qué habría faltado para decidir con certeza

- Compilar el EA y correrlo en el Strategy Tester de MT5 con ticks reales de Axi, mismo periodo.
- Si ahí la esperanza por operación no supera al control por un margen claro, se cierra.

## Cómo reproducir

1. Guardar las respuestas JSON de velas M1 de Axi en una carpeta.
2. `python3 backtest/cargar_velas.py <carpeta>` genera `axi_m1.npy`.
3. `python3 backtest/correr.py` imprime las tablas.
