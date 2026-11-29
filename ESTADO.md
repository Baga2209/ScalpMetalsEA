# ESTADO — ScalpMetalsEA

Actualizado: 2026-11-29 (tras revisión adversaria)

## Resumen en una línea
Prototipo v1.01 escrito y sin compilar. La revisión adversaria encontró 2 hallazgos críticos, 3 altos y 6 medios (ver BITACORA.md): **v1.01 no pasa a tester; hay que hacer v1.02 primero.** Sin bróker asignado, sin histórico, sin corridas. Fase: **investigación, pre-tester**.

## Ficha

| Campo | Valor |
|---|---|
| Fase | Investigación (nivel 1). No ha pasado por Strategy Tester |
| Versión vigente | `ScalpMetals_EA_v1.01.mq5` (sin compilar; con hallazgos abiertos, no apta para tester) |
| Próxima versión | v1.02: corrige los hallazgos de la revisión adversaria del 2026-11-29 |
| Versión anterior | `ScalpMetals_EA.mq5` v1.00 (conservada, no usar) |
| Bróker | Por definir. Candidatos: la demo de Axi (datos con spread real vía conector) o el bróker que ya tenga histórico de XAUUSD en `BOTS\_DATOS` |
| Cuenta | Ninguna asignada. Regla: una cuenta = un bot |
| Símbolo | XAUUSD. XAGUSD solo después de que el oro tenga sistema estable en demo de evaluación |
| Timeframe | M5 (análisis y gestión) |
| Preset | `presets/XAUUSD_M5_base_v1.01.set` = defaults del código, **sin calibrar** |
| Magic | 202609020 |
| Linaje | Teoría. Sin trader identificado ni resultados verificables detrás |
| CSV | `Common\Files\ScalpMetalsEA\v1.01\` |

## Pendientes, en orden

1. [ ] **v1.02** con los hallazgos de la revisión adversaria (BITACORA.md, 2026-11-29). Obligatorios: candado diario enclavado (1), plano en fin de semana y permanencia máxima (2), reconciliación tras TIMEOUT/PLACED (3), backoff en el cierre por candado global (4), reconciliación de cierres externos al iniciar, INOUT y stop-out (5), `g_lastBarTime` inicializado en `OnInit` (10), heartbeat sin efectos secundarios (14). También: sizing con slippage y comisión y redondeo por `lotStep` (6), chequeo de margen con `OrderCalcMargin` (7), `GlobalVariablesFlush()` tras cada candado (8), ajuste por depósitos/retiros (9), cortacircuito por errores repetidos (11). Documentar el peor caso del diario (18).
2. [ ] Compilar v1.02 en MetaEditor en la PC de los bots y corregir lo que marque. Criterio: 0 errores, 0 avisos.
3. [ ] Elegir bróker y cuenta demo. Adjuntar a XAUUSD M5 en demo, leer el bloque `DIAGNOSTICO E0` y copiarlo a `BITACORA.md`. En esa misma demo verificar los dos puntos marcados "verificar en demo": magic del deal de un cierre manual (5b) y retcode PLACED en ejecución a mercado (3).
4. [ ] Calibrar con el E0 los inputs en puntos y guardar el preset como `presets/<BROKER>_XAUUSD_M5_v1.02.set`.
5. [ ] Registrar el histórico XAUUSD M5 y M1 del bróker (ticks reales) en `datos/INDICE_DATOS.md`.
6. [ ] Escribir el experimento T1 en `BITACORA.md` y correr Strategy Tester con ticks reales, incluyendo gaps de domingo, NFP/CPI y laterales con latigazos. Percentiles y peor caso; `ORDER_MODIFY` por día.
7. [ ] Segunda revisión adversaria sobre v1.02 antes de demo.
8. [ ] Ficha de investigación del linaje. Si no aparece práctica real, sigue como teoría.
9. [ ] Demo de exploración, luego demo de evaluación con criterios congelados.

## Decisión vigente
Sigue en investigación. v1.01 no se compila ni se corre: se pasa directo a v1.02. No se adjunta a ninguna cuenta hasta cerrar los pendientes 1 a 6.

## Lo que no se hace
- No relajar candados para que opere más.
- No cambiar el `.mq5` por símbolo o bróker: preset nuevo.
- No dar por buena una corrida sin histórico registrado ni una corrida contaminada.
