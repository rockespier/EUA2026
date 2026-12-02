<!--
Plantilla para documentar un stored procedure. Copiar a docs/<Dominio>/<NombreSP>.md.
No dejar secciones vacías: si algo no aplica, escribir "N/A" y por qué.
-->

# `euroamer_admin_2008.VentasPaisAnual_Obtener`

| Campo | Valor |
|---|---|
| Dominio | `Reporte` |
| Repositorio (.NET) | `ReporteRepository.cs` |
| Método(s) que lo invoca | `ReporteRepository.VentasPaisAnual_Obtener` |
| Endpoint(s) de API | `<Controller.Accion (verbo HTTP + ruta)>` |
| Tipo de operación | `Lectura` |
| Última extracción de fuente | `2026-09-07` (ver `manifest.csv`) |
| `modify_date` en BD al extraer | `2026-02-26 08:36:45` |
| Archivo fuente | `../../sql/euroamer_admin_2008.VentasPaisAnual_Obtener.sql` |

## Propósito

Devuelve las ventas de un año agrupadas por país para Reportes > Ventas por Países
(vista anual). Según `@pTipoReporte` devuelve el importe vendido o la cantidad de ventas,
ordenado de mayor a menor.

## Parámetros

| Nombre | Tipo SQL | Dirección | Obligatorio | Descripción |
|---|---|---|---|---|
| `@pAnio` | `int` | IN | | |
| `@pTipoReporte` | `int` | IN | | |

## Tablas / vistas involucradas

| Objeto | Lectura | Escritura | Notas |
|---|---|---|---|
| `agencia` | ? | ? | _(auto-detectado — verificar contra el .sql)_ |
| `pais` | ? | ? | _(auto-detectado — verificar contra el .sql)_ |
| `venta` | ? | ? | _(auto-detectado — verificar contra el .sql)_ |

## Lógica de negocio relevante

- Solo ventas vigentes (`ventaEstadoId = 'V'`) del año de `ventaCreadoFecha`, agrupadas por país de la agencia.
- `@pTipoReporte = 1` (Importe): suma `ventaImporteVenta` (importe vendido), igual que el Dashboard
  (`Grafico_ObtenerNuevo`, opción 6 "VENTAS POR PAIS"), tanto en la columna `importe` como en el
  `ORDER BY`. Hasta #131 sumaba `ventaProductoImporte` (precio de lista).
- `@pTipoReporte = 2` (Cantidad): cuenta ventas (`COUNT(v.ventaid)`).
- Reglas de validación aplicadas (qué rechaza y con qué código/mensaje de error).
- Cálculos o transformaciones no obvias (redondeos, impuestos, tipos de cambio).
- Efectos secundarios (inserta en tabla de auditoría, dispara triggers, envía a cola, etc.).

## Dependencias

- Otros SPs/funciones que invoca: `<...>` (o "Ninguna").
- Triggers que dependen de las tablas que este SP modifica: `<...>` (o "Ninguno conocido").

## Manejo de errores

- Cómo comunica errores al llamador (`BEError`, código de retorno, `RAISERROR`, etc.).
- Casos conocidos de fallo silencioso o comportamiento no intuitivo.

## Rendimiento

- Índices que este SP necesita para evitar table scans, especialmente en filtros
  usados desde pantallas de listado/búsqueda avanzada (ver el caso real en
  `documentacion/sql/2026-09-04_venta_obtener_filtro_promotor.sql` de un filtro
  sin índice que causó lentitud reportada en producción).
- Volumetría esperada de las tablas involucradas y frecuencia de ejecución
  (por request de usuario, batch, reporte pesado, etc.).

## Riesgos / deuda técnica

- Cursor(es), SQL dinámico, `NOLOCK`, falta de índices esperados, transacciones largas, etc.
- Cualquier cosa que un DBA debería vigilar antes de tocar este SP.

## Historial de cambios documentados

| Fecha | Autor | Cambio |
|---|---|---|
| `2026-09-07` | `script (New-ProcedureDocs.ps1)` | Documentación inicial |
| `2026-12-02` | `#131 (RT-121)` | Modo Importe suma `ventaImporteVenta` en lugar de `ventaProductoImporte` (script `documentacion/sql/2026-12-02_ventas_pais_importe_venta.sql`) |

