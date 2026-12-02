/*
================================================================================
 Reportes de ventas por pais: sumar el importe vendido (ventaImporteVenta)
 Issue: #131 (rockespier/EUA2026) - [RT-121] REPORTES DE VENTAS DE MEXICO
================================================================================

 CAUSA
 -----
 Para el mismo pais y mes (ej. Mexico) el Dashboard y Reportes > Ventas por
 Paises muestran totales distintos (4713 vs 7289) porque suman columnas
 distintas de VENTA:

   - Dashboard ("VENTAS POR PAIS", SP Grafico_ObtenerNuevo, opcion 6):
     SUM(ventaImporteVenta) = importe efectivamente vendido.
   - Reportes > Ventas por Paises (SP VentasPaisMensual_Obtener y
     VentasPaisAnual_Obtener, modo @pTipoReporte = 1 "Importe"):
     SUM(ventaProductoImporte) = precio de lista del producto.

 DECISION
 --------
 Los reportes de ventas por pais pasan a sumar ventaImporteVenta (importe
 vendido), igual que el Dashboard, la liquidacion y los reportes de promotor.
 Solo cambia la columna sumada en el modo Importe:

   - VentasPaisMensual_Obtener: rama @pTipoReporte = 1 (1 aparicion).
   - VentasPaisAnual_Obtener: CASE de la columna importe y del ORDER BY
     (2 apariciones).

 Parametros, filtros, modo Cantidad (@pTipoReporte = 2), columnas de salida,
 orden y cursor quedan exactamente igual. No hay cambios de C#, API ni
 front-end. El Dashboard (Grafico_ObtenerNuevo) no se modifica.

 IMPORTANTE - REVISAR ANTES DE EJECUTAR / COORDINAR CON EL DBA
 ---------------------------------------------------------------
 Los dos procedimientos de abajo se copiaron de los snapshots extraidos el
 2026-09-07 (documentacion/stored-procedures/sql/):

   - VentasPaisMensual_Obtener: modificado en BD el 2025-12-31 07:04:52.
   - VentasPaisAnual_Obtener:   modificado en BD el 2026-02-26 08:36:45.

 Antes de ejecutar, comparar cada bloque contra la definicion viva en la BD
 (sp_helptext / OBJECT_DEFINITION, o SpExporter). Si el modify_date actual
 es posterior al indicado, alguien cambio el SP despues del snapshot:
 aplicar solo el reemplazo ventaProductoImporte -> ventaImporteVenta sobre
 la definicion viva en lugar de ejecutar este script tal cual.
================================================================================
*/

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [euroamer_admin_2008].[VentasPaisMensual_Obtener]
(
	
    @pAnio INT = 0 ,
	@pPaisId INT = 0,
	@pTipoReporte INT =1,
    @pPromotorId INT = 0,
    @pMes INT = 0
	
)
AS
BEGIN
	--VentasPaisMensual_Obtener 2025,2,1,133
	SET NOCOUNT ON;
	DECLARE @Nombre varchar(100)
	DECLARE @Mes varchar(30)
	DECLARE @importe decimal(18,4)
	DECLARE @agenciaId integer
	DECLARE @situacionId char(1)
	DECLARE @anio integer
	DECLARE @paisId integer
	DECLARE @tipoReporte integer
	DECLARE @TOTAL decimal(18,4)
	

	CREATE TABLE #Resultado
	   (   
	   nombre varchar(100),
	   mes varchar(30),
	   importe decimal(18,4),
	   agenciaId integer,
	   situacionId char(1),
	   anio integer,
	   paisId integer,
	   tipoReporte integer
	   ) 

	SET @TOTAL = 0

	IF @pTipoReporte = 1
	BEGIN
	 --Importe
	  DECLARE db_cursor CURSOR FOR
	 select UPPER(paisnombre) Pais,
	 euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
	 sum(ventaImporteVenta) resultado,
	 0 usuarioId,
			0 ventaSituacionId,
			@pAnio anio,
			agenciapaisid,
			@pTipoReporte
		from venta, agencia, pais 
		where ventaEstadoId='V'
		--and ventaSituacionId='C'
		and year(ventaCreadoFecha) = @pAnio
		  and (@pMes = 0 or month(ventaCreadoFecha) = @pMes)
		and ventausuarioagenciaid = agenciaid
		and agenciapaisid = paisid
		and (@pPaisId = agenciapaisid or @pPaisId = 0)
		and (@pPromotorId = 0 or agenciaPromotorId = @pPromotorId)
		group by paisnombre,month(ventaCreadoFecha),  agenciapaisid
		order by month(ventaCreadoFecha) 
		OPEN db_cursor;
			FETCH db_cursor INTO @Nombre,@mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte
			WHILE @@FETCH_STATUS = 0
				BEGIN

				insert into #Resultado VALUES(@Nombre,@mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte)

				SET @TOTAL = @TOTAL + @importe;
			
				FETCH db_cursor INTO	 @Nombre,@mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte;
				END;
			CLOSE db_cursor;
			DEALLOCATE db_cursor;  
	 				   
			
	END
	ELSE
	BEGIN
	DECLARE db_cursor CURSOR FOR
		 select paisnombre Pais,
	 euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
	 count(ventaid) resultado,
	 0 usuarioId,
			0 ventaSituacionId,
			@pAnio anio,
			agenciapaisid,
			@pTipoReporte
		from venta, agencia, pais 
		where ventaEstadoId='V'
		--and ventaSituacionId='C'
		and year(ventaCreadoFecha) = @pAnio
		  and (@pMes = 0 or month(ventaCreadoFecha) = @pMes)
		and ventausuarioagenciaid = agenciaid
		and agenciapaisid = paisid
		and (@pPaisId = agenciapaisid or @pPaisId = 0)
		and (@pPromotorId = 0 or agenciaPromotorId = @pPromotorId)
		group by paisnombre,month(ventaCreadoFecha),  agenciapaisid
		order by month(ventaCreadoFecha) 
		OPEN db_cursor;
			FETCH db_cursor INTO @Nombre,@mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte
			WHILE @@FETCH_STATUS = 0
				BEGIN

				insert into #Resultado VALUES(@Nombre,@mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte)

				SET @TOTAL = @TOTAL + @importe;
			
				FETCH db_cursor INTO	 @Nombre,@mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte;
				END;
			CLOSE db_cursor;
			DEALLOCATE db_cursor;  				
	END

	--insert into #Resultado(Nombre,mes,importe) values('','Total',@TOTAL)
	select nombre, mes, importe, agenciaId, situacionId, anio, paisId,tipoReporte from #Resultado, MES where mes = mesNombre order by importe desc,mesId,nombre

END
GO

ALTER PROCEDURE [euroamer_admin_2008].[VentasPaisAnual_Obtener]
(
	@pAnio INT = 0,
	@pTipoReporte INT = 1
)
AS
BEGIN
	--VentasPaisAnual_Obtener 2025,1
	--VentasPaisAnual_Obtener 2026,1
	SET NOCOUNT ON;

	-- Validar parámetros de entrada
	IF @pAnio <= 0 OR @pTipoReporte NOT IN (1, 2)
	BEGIN
		RAISERROR('Parámetros inválidos: @pAnio debe ser mayor a 0 y @pTipoReporte debe ser 1 o 2', 16, 1);
		RETURN;
	END

	-- Usar SET BASED approach en lugar de cursores
	-- @pTipoReporte = 1: Importe (SUM)
	-- @pTipoReporte = 2: Cantidad (COUNT)
	SELECT
		p.paisnombre AS nombre,
		'' AS mes,
		CASE
			WHEN @pTipoReporte = 1 THEN SUM(v.ventaImporteVenta)
			ELSE COUNT(v.ventaid)
		END AS importe,
		0 AS agenciaId,
		0 AS situacionId,
		@pAnio AS anio,
		a.agenciapaisid AS paisId,
		@pTipoReporte AS tipoReporte
	FROM venta v
	INNER JOIN agencia a ON v.ventausuarioagenciaid = a.agenciaid
	INNER JOIN pais p ON a.agenciapaisid = p.paisid
	WHERE v.ventaEstadoId = 'V'
	  AND YEAR(v.ventaCreadoFecha) = @pAnio
	GROUP BY p.paisnombre, a.agenciapaisid
	ORDER BY
		CASE
			WHEN @pTipoReporte = 1 THEN SUM(v.ventaImporteVenta)
			ELSE COUNT(v.ventaid)
		END DESC;

END
GO

/*
================================================================================
 VERIFICACION (solo lectura, no modifica datos)
 Ejecutar despues de aplicar los ALTER. Para un pais y mes (ejemplo: Mexico,
 noviembre 2026) ambos totales DEBEN COINCIDIR:
   1) total con la logica del Dashboard (Grafico_ObtenerNuevo, opcion 6);
   2) columna "importe" de VentasPaisMensual_Obtener con @pTipoReporte = 1.
 Usar un usuario administrador (sin filtro de agencia/promotor) y mes completo.
================================================================================

DECLARE @PaisId INT = (SELECT paisId FROM pais WHERE UPPER(paisNombre) LIKE 'M_XICO'); -- o el paisId directo
DECLARE @FechaInicio DATETIME = '2026-11-01';
DECLARE @FechaFin DATETIME = '2026-12-01';

-- 1) Logica del Dashboard
SELECT SUM(v.ventaImporteVenta) AS totalDashboard
FROM venta v
INNER JOIN agencia a ON v.ventaUsuarioAgenciaId = a.agenciaId
INNER JOIN pais p ON a.agenciaPaisId = p.paisId
WHERE v.ventaEstadoId = 'V'
  AND v.ventaCreadoFecha >= @FechaInicio
  AND v.ventaCreadoFecha < @FechaFin
  AND a.agenciaPaisId = @PaisId;

-- 2) Reporte mensual (debe dar el mismo importe que totalDashboard)
EXEC [euroamer_admin_2008].[VentasPaisMensual_Obtener]
    @pAnio = 2026,
    @pPaisId = @PaisId,
    @pTipoReporte = 1,
    @pPromotorId = 0,
    @pMes = 11;
*/
