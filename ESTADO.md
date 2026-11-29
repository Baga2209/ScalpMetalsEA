# ESTADO — ScalpMetalsEA

Actualizado: 2026-11-29

## Resumen en una línea
Prototipo v1.01 escrito y sin compilar; sin bróker asignado, sin histórico registrado, sin ninguna corrida. Fase: **investigación, pre-tester**.

## Ficha

| Campo | Valor |
|---|---|
| Fase | Investigación (nivel 1). No ha pasado por Strategy Tester |
| Versión vigente | `ScalpMetals_EA_v1.01.mq5` (sin compilar en MetaEditor todavía) |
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

1. [ ] Compilar v1.01 en MetaEditor en la PC de los bots y corregir lo que marque. Criterio: 0 errores, 0 avisos.
2. [ ] Elegir bróker y cuenta demo. Adjuntar el EA a un gráfico XAUUSD M5 en demo, leer el bloque `DIAGNOSTICO E0` del log y copiarlo a `BITACORA.md`.
3. [ ] Calibrar con el E0 los inputs en puntos (ATR mín/máx, spread máx, SL mín, BE, trailing, mejora mínima) y guardar el preset como `presets/<BROKER>_XAUUSD_M5_v1.01.set`. El preset base queda como referencia de defaults.
4. [ ] Registrar el histórico XAUUSD M5 y M1 del bróker elegido (ticks reales) en `datos/INDICE_DATOS.md`, con rango, número de velas y huecos. Si falta rango, programar la descarga con mercado abierto.
5. [ ] Escribir en `BITACORA.md` el experimento T1: configuración, periodo, criterio de éxito y criterio de muerte. Después correr Strategy Tester con ticks reales, incluyendo gaps de domingo, NFP/CPI y laterales con latigazos. Reportar percentiles y peor caso, no promedios; anotar `ORDER_MODIFY` por día (columna `modify_hoy`, filas `DIA`).
6. [ ] Revisión adversaria del código de riesgo y ejecución por un segundo agente (Codex u otro) antes de demo.
7. [ ] Ficha de investigación del linaje: buscar traders que operen Bollinger + RSI en oro M5 en real con resultados verificables. Si no aparece, la estrategia sigue marcada como teoría.
8. [ ] Demo de exploración, luego demo de evaluación con criterios congelados.

## Decisión vigente
Sigue en investigación. No se adjunta a ninguna cuenta hasta cerrar los pendientes 1 a 5.

## Lo que no se hace
- No relajar candados para que opere más.
- No cambiar el `.mq5` por símbolo o bróker: preset nuevo.
- No dar por buena una corrida sin histórico registrado ni una corrida contaminada.
