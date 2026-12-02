/*
================================================================================
 Reportes de ventas por agencia, producto, rango de edad y promotor: sumar el
 importe vendido (ventaImporteVenta)
 Issue: #133 (rockespier/EUA2026) - Alinear reportes de ventas al importe
 vendido (ventaImporteVenta). Continuacion de #131 / PR #132.
================================================================================

 CAUSA
 -----
 Estos reportes suman ventaProductoImporte (precio de lista del producto) en
 su modo Importe, por lo que sus totales no coinciden con el Dashboard
 (SP Grafico_ObtenerNuevo), que suma ventaImporteVenta (importe efectivamente
 vendido):

   - VentasAgencia_Obtener           (Reportes > Ventas por agencia, anual)
   - VentasAgenciaMensuales_Obtener  (Reportes > Ventas por agencia, mensual)
   - VentasProductoMensuales_Obtener (Reportes > Ventas por producto)
   - Ventas_RangoEdad_Obtener        (Reportes > Ventas por rango de edad)
   - GraficoReporte_Obtener          (graficos del promotor, opciones 1 y 2)

 DECISION
 --------
 Se aplica el criterio fijado en #131 / PR #132: los reportes de ventas suman
 ventaImporteVenta (importe vendido), igual que el Dashboard. Solo cambia la
 columna sumada / ordenada en el modo Importe:

   - VentasAgencia_Obtener: rama @pTipoReporte = 1, columna Importe y
     ORDER BY (2 apariciones).
   - VentasAgenciaMensuales_Obtener: rama @pTipoReporte = 1 (1 aparicion).
   - VentasProductoMensuales_Obtener: rama @pTipoReporte = 1 (1 aparicion).
   - Ventas_RangoEdad_Obtener: ramas @pTipoReporte = 1 y 3 (2 apariciones).
   - GraficoReporte_Obtener: opciones 1 y 2, SUM interno que llena
     #TMP_VENTAS1 / #TMP_VENTAS2 (2 apariciones). Se conserva el alias de la
     columna temporal (ventaProductoImporte), asi que las lecturas
     a.ventaProductoImporte y la columna de salida "ventas" no cambian.

 Parametros, filtros, modos Cantidad, top N, columnas de salida, orden,
 cursores y print quedan exactamente igual. No hay cambios de C#, API ni
 front-end. El Dashboard (Grafico_ObtenerNuevo) no se modifica.

 IMPORTANTE - REVISAR ANTES DE EJECUTAR / COORDINAR CON EL DBA
 ---------------------------------------------------------------
 Los cinco procedimientos de abajo se copiaron de los snapshots extraidos el
 2026-09-07 (documentacion/stored-procedures/sql/):

   - VentasAgencia_Obtener:           modificado en BD el 2025-10-01 03:15:24.
   - VentasAgenciaMensuales_Obtener:  modificado en BD el 2026-01-07 02:59:53.
   - VentasProductoMensuales_Obtener: modificado en BD el 2025-03-27 08:28:17.
   - Ventas_RangoEdad_Obtener:        modificado en BD el 2025-04-29 08:52:49.
   - GraficoReporte_Obtener:          modificado en BD el 2024-11-18 06:10:01.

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

ALTER PROCEDURE [euroamer_admin_2008].[VentasAgencia_Obtener]
(
	@pPAIS_Id INT = 0,
	@pSituacion_Id VARCHAR(1) = '0',
    @pAnio INT = 0 ,
	@pTipoReporte INT,
	@pPromotorId INT = 0 
)
AS
BEGIN
	--VentasAgencia_Obtener 1,'0',2025,1,0
	SET NOCOUNT ON;

	DECLARE @agenciaNombre varchar(100)
	DECLARE @importe decimal(18,4)
	DECLARE @agenciaId integer
	DECLARE @situacionId char(1)
	DECLARE @anio integer
	DECLARE @paisId integer
	DECLARE @tipoReporte integer
	DECLARE @TOTAL decimal(18,4)
	DECLARE @PerfilId integer

	select @PerfilId = usuarioPerfilId from usuario where usuarioid= @pPromotorId

	if @PerfilId <> 6 
	    begin
			set @pPromotorId = 0
		end

	CREATE TABLE #Resultado
	   (   
	   nombre varchar(100),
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

		DECLARE db_cursor CURSOR FOR		
		select top 20 agencianombre,sum(ventaImporteVenta) Importe,ventausuarioagenciaid,'' ventaSituacionId,@pAnio Anio,agenciapaisid,@pTipoReporte TipoReporte
		from venta, agencia 
		where ventaEstadoId='V'	and 
		(@pSituacion_Id = '0' or ventaSituacionId = @pSituacion_Id) AND
		year(ventaCreadoFecha) = @pAnio AND
		ventausuarioagenciaid = agenciaid AND 
		(@pPromotorId=0 OR agenciapromotorid = @pPromotorId) AND
		(@pPAIS_Id=0 OR agenciapaisid = @pPAIS_Id) 
		group by ventausuarioagenciaid, agencianombre,agenciapaisid
		order by sum(ventaImporteVenta) desc; 

		OPEN db_cursor;
		FETCH db_cursor INTO @agenciaNombre, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte
		WHILE @@FETCH_STATUS = 0
			BEGIN

			insert into #Resultado VALUES(@agenciaNombre, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte)

			SET @TOTAL = @TOTAL + @importe;
			
			FETCH db_cursor INTO	 @agenciaNombre, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte;
			END;
		CLOSE db_cursor;
		DEALLOCATE db_cursor;

	END
	ELSE
	BEGIN

		--Anual
		DECLARE db_cursor CURSOR FOR 
		select top 20 agencianombre ,count(ventaid) cantidad,ventausuarioagenciaid,'' ventaSituacionId
		,@pAnio Anio,agenciapaisid,@pTipoReporte TipoReporte
		from venta, agencia 
		where ventaEstadoId='V' and
		(@pSituacion_Id = '0' or ventaSituacionId = @pSituacion_Id) AND 
		year(ventaCreadoFecha) = @pAnio AND
		ventausuarioagenciaid = agenciaid AND 
		(@pPromotorId=0 OR agenciapromotorid = @pPromotorId) AND
		(@pPAIS_Id=0 OR agenciapaisid = @pPAIS_Id) 
		group by ventausuarioagenciaid, agencianombre,agenciapaisid		
		order by count(ventaid) desc

		OPEN db_cursor;
		FETCH db_cursor INTO @agenciaNombre, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte
		WHILE @@FETCH_STATUS = 0
			BEGIN

			insert into #Resultado VALUES(@agenciaNombre, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte)

			SET @TOTAL = @TOTAL + @importe;
			
			FETCH db_cursor INTO	 @agenciaNombre, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte;
			END;
		CLOSE db_cursor;
		DEALLOCATE db_cursor;
	END

	--insert into #Resultado(nombre,importe) values('Total',@TOTAL)

	select * from #Resultado
END
GO

ALTER PROCEDURE [euroamer_admin_2008].[VentasAgenciaMensuales_Obtener]
(
	@pPAIS_Id INT = 0,
	@pSituacion_Id VARCHAR(1) = '0',
    @pAnio INT = 0 ,
	@pTipoReporte INT,
	@pAgenciaId INT ,
	@pPromotorId INT = 0,
    @pMes INT = 0 
)
AS
BEGIN
	--exec VentasAgenciaMensuales_Obtener 1,'0',2024,1,920,0
	--exec VentasAgenciaMensuales_Obtener 1,'0',2025,1,0,0
	SET NOCOUNT ON;
	DECLARE @agenciaNombre varchar(100)
	DECLARE @promotorNombre varchar(100)
	DECLARE @Mes varchar(30)
	DECLARE @importe decimal(18,4)
	DECLARE @agenciaId integer
	DECLARE @situacionId char(1)
	DECLARE @anio integer
	DECLARE @paisId integer
	DECLARE @tipoReporte integer
	DECLARE @TOTAL decimal(18,4)
	DECLARE @PerfilId integer

	select @PerfilId = isnull(usuarioPerfilId,0) from usuario where usuarioid= @pPromotorId

	if @PerfilId <> 6 
	    begin
			set @pPromotorId = 0
		end

	print @pPromotorId
	
	CREATE TABLE #Resultado
	   (   
	   nombre varchar(100),
	   mes varchar(30),
	   importe decimal(18,4),
	   agenciaId integer,
	   situacionId char(1),
	   anio integer,
	   paisId integer,
	   tipoReporte integer,
       promotorNombre varchar(100)
	   ) 

	SET @TOTAL = 0

	IF @pTipoReporte = 1
	BEGIN
			DECLARE db_cursor CURSOR FOR	
			select top 50 UPPER(agencianombre) nombre,
			euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
			sum(ventaImporteVenta) resultado,ventausuarioagenciaid,0 ventaSituacionId,
			@pAnio anio,agenciapaisid,	@pTipoReporte,euroamer_admin_2008.Usuario_RecuperarNombrexID(agencia.agenciaPromotorId)
			from venta, agencia 
			where ventaEstadoId='V'
			and ventausuarioagenciaid = agenciaid
			and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
			and year(ventaCreadoFecha) = @pAnio			
			and (@pMes = 0 or month(ventaCreadoFecha) = @pMes)
			and (@pAgenciaId=0 OR agenciaid = @pAgenciaId)
			and agenciapaisid = @pPAIS_Id
			and (@pPromotorId=0 OR agenciapromotorid = @pPromotorId) 
			group by ventausuarioagenciaid, agencianombre, month(ventaCreadoFecha),ventausuarioagenciaid,agenciapaisid,agenciaPromotorId
			order by month(ventaCreadoFecha)
			OPEN db_cursor;
		FETCH db_cursor INTO @agenciaNombre,@Mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte, @promotorNombre
		WHILE @@FETCH_STATUS = 0
			BEGIN

			insert into #Resultado VALUES(@agenciaNombre,@Mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte, @promotorNombre)
            print @importe;
			SET @TOTAL = @TOTAL + @importe;
			
			FETCH db_cursor INTO @agenciaNombre,@Mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte, @promotorNombre;
			END;
		CLOSE db_cursor;
		DEALLOCATE db_cursor;
		
	END
	ELSE
	BEGIN
		DECLARE db_cursor CURSOR FOR	
		select top 50 agencianombre nombre,
		euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
		count(ventaid) resultado,
		ventausuarioagenciaid,
		0,
		@pAnio anio,
		agenciapaisid,
		@pTipoReporte,
		euroamer_admin_2008.Usuario_RecuperarNombrexID(agencia.agenciaPromotorId)
		from venta, agencia 
		where ventaEstadoId='V'
		and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
		and year(ventaCreadoFecha) =@pAnio
		and ventausuarioagenciaid = agenciaid
		and (@pAgenciaId=0 OR agenciaid = @pAgenciaId)
		and agenciapaisid = @pPAIS_Id
		and (@pPromotorId=0 OR agenciapromotorid = @pPromotorId) 
		and (@pMes = 0 or month(ventaCreadoFecha) = @pMes)
		group by ventausuarioagenciaid, agencianombre, month(ventaCreadoFecha),ventausuarioagenciaid,agenciapaisid,agenciaPromotorId
		order by month(ventaCreadoFecha)
		OPEN db_cursor;
		FETCH db_cursor INTO @agenciaNombre,@Mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte,@promotorNombre
		WHILE @@FETCH_STATUS = 0
			BEGIN

			insert into #Resultado VALUES(@agenciaNombre,@Mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte,@promotorNombre)

			SET @TOTAL = @TOTAL + @importe;
			
			FETCH db_cursor INTO	 @agenciaNombre,@Mes, @importe, @agenciaId, @situacionId, @anio, @paisId, @tipoReporte,@promotorNombre;
			END;
		CLOSE db_cursor;
		DEALLOCATE db_cursor;
	END

	--insert into #Resultado(nombre,importe) values('Total',@TOTAL)

	select nombre, mes, importe, agenciaId, situacionId, anio, paisId,tipoReporte,promotorNombre from #Resultado, MES where mes = mesNombre order by importe desc,mesId,nombre

END
GO

ALTER PROCEDURE [euroamer_admin_2008].[VentasProductoMensuales_Obtener]
(
	@pPAIS_Id INT = 0,
	@pSituacion_Id VARCHAR(1) = '',
    @pAnio INT = 0 ,
	@pTipoReporte INT,
	@pAgenciaId INT ,
	@pPromotorId INT = 0,
    @pProductoId INT = 0 
)
AS
BEGIN
	--exec VentasProductoMensuales_Obtener 1,'',2025,1,0,0
	SET NOCOUNT ON;
	DECLARE @agenciaNombre varchar(100)
	DECLARE @Mes varchar(30)
	DECLARE @importe decimal(18,4)
	DECLARE @situacionId char(1)
	DECLARE @anio integer
	DECLARE @tipoReporte integer
	DECLARE @TOTAL decimal(18,4)
	DECLARE @PerfilId integer

	select @PerfilId = usuarioPerfilId from usuario where usuarioid= @pPromotorId

	if @PerfilId <> 6 
	    begin
			set @pPromotorId = 0
		end

	CREATE TABLE #Resultado
	   (   
	   nombre varchar(100),
	   mes varchar(30),
	   importe decimal(18,4),
	   situacionId char(1),
	   anio integer,
	   tipoReporte integer
	   ) 

	SET @TOTAL = 0

	IF @pTipoReporte = 1
	BEGIN
			DECLARE db_cursor CURSOR FOR	
			select productoNombre,
			euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
			sum(ventaImporteVenta) resultado,
			0 ventaSituacionId,
			@pAnio anio,
			@pTipoReporte
			from venta, PRODUCTO
			where ventaEstadoId='V'
		    and ventaProductoId = productoId
			and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
			and year(ventaCreadoFecha) = @pAnio
			and (@pProductoId = 0 or productoId = @pProductoId)
			and ventausuarioagenciaid in ( select agenciaid
			                               from agencia
			                               where agenciapaisid = @pPAIS_Id AND
			                                     (@pAgenciaId=0 OR agenciaid = @pAgenciaId) AND
			                                     (@pPromotorId=0 OR agenciapromotorid = @pPromotorId))
			group by ventaProductoId, productoNombre, month(ventaCreadoFecha)
			order by month(ventaCreadoFecha),productoNombre
			OPEN db_cursor;
		FETCH db_cursor INTO @agenciaNombre,@Mes, @importe,  @situacionId, @anio,  @tipoReporte
		WHILE @@FETCH_STATUS = 0
			BEGIN

			insert into #Resultado VALUES(@agenciaNombre,@Mes, @importe,  @situacionId, @anio,  @tipoReporte)

			SET @TOTAL = @TOTAL + @importe;
			
			FETCH db_cursor INTO	 @agenciaNombre,@Mes, @importe,  @situacionId, @anio,  @tipoReporte;
			END;
		CLOSE db_cursor;
		DEALLOCATE db_cursor;
		
	END
	ELSE
	BEGIN
		DECLARE db_cursor CURSOR FOR	
		select productonombre,
		euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
		count(ventaid) resultado,
		0,
		@pAnio anio,
		@pTipoReporte
		from venta, PRODUCTO
		where ventaEstadoId='V'
		and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
		and ventaProductoId = productoId
		and (@pProductoId = 0 or productoId = @pProductoId)
		and year(ventaCreadoFecha) =@pAnio
		and ventausuarioagenciaid in ( select agenciaid
		                               from agencia
		                               where agenciapaisid = @pPAIS_Id AND
		                                     (@pAgenciaId=0 OR agenciaid = @pAgenciaId) AND
		                                     (@pPromotorId=0 OR agenciapromotorid = @pPromotorId))
		group by ventaProductoId, productonombre, month(ventaCreadoFecha)
		order by month(ventaCreadoFecha),productoNombre
		OPEN db_cursor;
		FETCH db_cursor INTO @agenciaNombre,@Mes, @importe, @situacionId, @anio, @tipoReporte
		WHILE @@FETCH_STATUS = 0
			BEGIN

			insert into #Resultado VALUES(@agenciaNombre,@Mes, @importe, @situacionId, @anio, @tipoReporte)

			SET @TOTAL = @TOTAL + @importe;
			
			FETCH db_cursor INTO	 @agenciaNombre,@Mes, @importe, @situacionId, @anio, @tipoReporte;
			END;
		CLOSE db_cursor;
		DEALLOCATE db_cursor;
	END

	--insert into #Resultado(nombre,importe) values('Total',@TOTAL)

	select * from #Resultado

END
GO

ALTER PROCEDURE [euroamer_admin_2008].[Ventas_RangoEdad_Obtener]
	@pGRUPO_Id INT = 0,
    @pPAIS_Id INT = 0,
	@pSituacion_Id VARCHAR(1) = '0',
    @pAnio INT = 0 ,
    @pMes INT = 0 ,
	@pTipoReporte INT, --1 importe agrupado | 2 cantidad agrupado | 3 importe detallado | 4 cantidad agrupada
	@pAgenciaId INT ,
	@pPromotorId INT = 0,
    @pProductoId INT = 0
AS
BEGIN

	SET NOCOUNT ON;
    --exec Ventas_RangoEdad_Obtener 1,1,'0',2024,0,1,0,0,0
	--exec Ventas_RangoEdad_Obtener 1,1,'0',2024,0,2,0,0,0
    --exec Ventas_RangoEdad_Obtener 1,1,'0',2024,0,3,0,0,0

	--exec Ventas_RangoEdad_Obtener 2,1,'0',2024,0,2,0,0,0

	DECLARE @ventarangoedadNombre varchar(20),@ventarangoedadValor_min int,@ventarangoedadValor_max int,@PerfilId int
	select @PerfilId = usuarioPerfilId from usuario where usuarioid= @pPromotorId

	if @PerfilId <> 6 
	    begin
			set @pPromotorId = 0
		end

	CREATE TABLE #Resultado
	   (
	   anio int,
	   mes varchar(10),
       nombre varchar(70),
	   importe decimal(18,4)	,
	   tipoReporte integer   
	   ) 

    DECLARE db_cursor CURSOR FOR
	select UPPER(ventarangoedadNombre),ventarangoedadValor_min,ventarangoedadValor_max
	from VENTA_RANGO_EDAD where ventarangoedadGrupo_id = @pGRUPO_Id
    OPEN db_cursor;
		FETCH db_cursor INTO @ventarangoedadNombre,@ventarangoedadValor_min, @ventarangoedadValor_max
		WHILE @@FETCH_STATUS = 0
			BEGIN
                if @pTipoReporte = 1
                    begin
                        insert into #Resultado
                        select year(ventaCreadoFecha),
                               '' mes,
                               @ventarangoedadNombre nombre,
                        sum(ventaImporteVenta) resultado,@pTipoReporte
                        from venta
                        where ventaEstadoId='V'
                        and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
                        and year(ventaCreadoFecha) = @pAnio
                        and (@pMes = 0 or month(ventaCreadoFecha) = @pMes )
                        and (@pProductoId = 0 or ventaProductoId = @pProductoId)
                        and ventausuarioagenciaid in ( select agenciaid
                                                       from agencia
                                                       where agenciapaisid = @pPAIS_Id AND
                                                             (@pAgenciaId=0 OR agenciaid = @pAgenciaId) AND
                                                             (@pPromotorId=0 OR agenciapromotorid = @pPromotorId))
                        and (ventaClienteEdad >= @ventarangoedadValor_min and ventaClienteEdad <= @ventarangoedadValor_max)
                        group by year(ventaCreadoFecha)
                    end
                else
                    begin
                        if @pTipoReporte = 2
                        begin
                             insert into #Resultado
                            select year(ventaCreadoFecha),
                                   '' mes,
                                   @ventarangoedadNombre nombre,
                            count(ventaId) resultado,@pTipoReporte
                            from venta
                            where ventaEstadoId='V'
                            and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
                            and year(ventaCreadoFecha) = @pAnio
                            and (@pMes = 0 or month(ventaCreadoFecha) = @pMes )
                            and (@pProductoId = 0 or ventaProductoId = @pProductoId)
                            and ventausuarioagenciaid in ( select agenciaid
                                                           from agencia
                                                           where agenciapaisid = @pPAIS_Id AND
                                                                 (@pAgenciaId=0 OR agenciaid = @pAgenciaId) AND
                                                                 (@pPromotorId=0 OR agenciapromotorid = @pPromotorId))
                            and (ventaClienteEdad >= @ventarangoedadValor_min and ventaClienteEdad <= @ventarangoedadValor_max)
                            group by year(ventaCreadoFecha)
                        end
                        else
                            begin
                                if @pTipoReporte = 3
                                begin
                                     insert into #Resultado
                                    select year(ventaCreadoFecha),
                                           euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
                                           @ventarangoedadNombre nombre,
                                    sum(ventaImporteVenta) resultado,@pTipoReporte
                                    from venta
                                    where ventaEstadoId='V'
                                    and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
                                    and year(ventaCreadoFecha) = @pAnio
                                    and (@pMes = 0 or month(ventaCreadoFecha) = @pMes )
                                    and (@pProductoId = 0 or ventaProductoId = @pProductoId)
                                    and ventausuarioagenciaid in ( select agenciaid
                                                                   from agencia
                                                                   where agenciapaisid = @pPAIS_Id AND
                                                                         (@pAgenciaId=0 OR agenciaid = @pAgenciaId) AND
                                                                         (@pPromotorId=0 OR agenciapromotorid = @pPromotorId))
                                    and (ventaClienteEdad >= @ventarangoedadValor_min and ventaClienteEdad <= @ventarangoedadValor_max)
                                    group by year(ventaCreadoFecha),month(ventaCreadoFecha)
                                end
                                else
                                    begin
                                         insert into #Resultado
                                        select year(ventaCreadoFecha),
                                               euroamer_admin_2008.Mes_RecuperarNombre(month(ventaCreadoFecha)) mes,
                                               @ventarangoedadNombre nombre,
                                        count(ventaId) resultado,@pTipoReporte
                                        from venta
                                        where ventaEstadoId='V'
                                        and (@pSituacion_Id='0' or ventaSituacionId = @pSituacion_Id)
                                        and year(ventaCreadoFecha) = @pAnio
                                        and (@pMes = 0 or month(ventaCreadoFecha) = @pMes )
                                        and (@pProductoId = 0 or ventaProductoId = @pProductoId)
                                        and ventausuarioagenciaid in ( select agenciaid
                                                                       from agencia
                                                                       where agenciapaisid = @pPAIS_Id AND
                                                                             (@pAgenciaId=0 OR agenciaid = @pAgenciaId) AND
                                                                             (@pPromotorId=0 OR agenciapromotorid = @pPromotorId))
                                        and (ventaClienteEdad >= @ventarangoedadValor_min and ventaClienteEdad <= @ventarangoedadValor_max)
                                        group by year(ventaCreadoFecha),month(ventaCreadoFecha)
                                    end
                            end
                    end

            FETCH db_cursor INTO @ventarangoedadNombre,@ventarangoedadValor_min, @ventarangoedadValor_max
			END;
		CLOSE db_cursor;
		DEALLOCATE db_cursor;
	
	select * from  #Resultado
END
GO

ALTER PROCEDURE [euroamer_admin_2008].[GraficoReporte_Obtener] 
	@pGRAFICO_Opcion INT,
	@pGRAFICO_FechaInicial DATE,
	@pGRAFICO_FechaFinal DATE,
	@pGRAFICO_ID INT = 0
AS
BEGIN
	SET NOCOUNT ON;
	
	declare @pGRAFICO_FechaFinal_p date=@pGRAFICO_FechaFinal;
	declare @pGRAFICO_FechaFinal_f datetime2; 
	set @pGRAFICO_FechaFinal_f = @pGRAFICO_FechaFinal_p
	set @pGRAFICO_FechaFinal_f = DATEADD(ns, -100, DATEADD(s, 86400, @pGRAFICO_FechaFinal_f))

	IF @pGRAFICO_Opcion = 1 --TOTAL VENTAS ACUMULADAS POR MES Y POR PROMOTOR 
		BEGIN
		
			SELECT	a.agenciaPromotorId, month(v.ventaCreadoFecha) mes, year(v.ventaCreadoFecha) anho, SUM(ventaImporteVenta) ventaProductoImporte
			INTO	#TMP_VENTAS1
	     	FROM	VENTA v, AGENCIA a
			WHERE	v.ventaUsuarioAgenciaId = a.agenciaId AND
					CONVERT(DATETIME, v.ventaCreadoFecha, 112) BETWEEN CONVERT(DATETIME, @pGRAFICO_FechaInicial, 112) AND CONVERT(DATETIME, @pGRAFICO_FechaFinal_f, 112) AND
					v.ventaEstadoId = 'V'
			GROUP BY a.agenciaPromotorId, month(v.ventaCreadoFecha), year(v.ventaCreadoFecha)
			
			SELECT	a.anho, (select valortiponombre from VALORES_TIPO where valortipocolumnatabla='numMesesDescripcion' and valortipoid=cast(a.mes as varchar)) +'/'+  cast(a.anho as varchar)  elmes,  sum(a.ventaProductoImporte) ventas
			FROM	#TMP_VENTAS1 a, USUARIO p
			WHERE	a.agenciaPromotorId= p.usuarioId
			and a.agenciaPromotorId=@pGRAFICO_ID
			and a.anho >= year(@pGRAFICO_FechaInicial) and a.anho <= year(@pGRAFICO_FechaFinal_p)
			GROUP BY a.anho, a.mes
			order by a.anho,a.mes
			
			drop table #TMP_VENTAS1
		END

	ELSE IF @pGRAFICO_Opcion = 2 --TOTAL VENTAS ACUMULADAS POR AGENCIA 
		BEGIN
		
			SELECT	a.agenciaPromotorId, a.agenciaId,replace(a.agenciaNombre,char(39),'_') agenciaNombre, SUM(ventaImporteVenta) ventaProductoImporte
			INTO	#TMP_VENTAS2
	     	FROM	VENTA v, AGENCIA a
			WHERE	v.ventaUsuarioAgenciaId = a.agenciaId AND
					CONVERT(DATETIME, v.ventaCreadoFecha, 112) BETWEEN CONVERT(DATETIME, @pGRAFICO_FechaInicial, 112) AND CONVERT(DATETIME, @pGRAFICO_FechaFinal_f, 112) AND
					v.ventaEstadoId = 'V'
			GROUP BY a.agenciaPromotorId, a.agenciaId,a.agenciaNombre
						
			SELECT top 20 1, a.agenciaNombre, sum(a.ventaProductoImporte) ventas
			FROM	#TMP_VENTAS2 a
			WHERE	a.agenciaPromotorId=@pGRAFICO_ID
			GROUP BY a.agenciaNombre
			order by sum(a.ventaProductoImporte) desc
			
			drop table #TMP_VENTAS2
		END
END
GO

/*
================================================================================
 VERIFICACION (solo lectura, no modifica datos)
 Ejecutar despues de aplicar los ALTER. Para una agencia, pais, anio y mes
 (ejemplo: agencia 920, pais 1, noviembre 2026) ambos totales DEBEN COINCIDIR:
   1) total con la logica del Dashboard (Grafico_ObtenerNuevo): ventas
      vigentes, SUM(ventaImporteVenta), agencia via ventaUsuarioAgenciaId;
   2) columna "importe" de VentasAgenciaMensuales_Obtener con
      @pTipoReporte = 1, @pSituacion_Id = '0' y @pPromotorId = 0.
================================================================================

DECLARE @AgenciaId INT = 920;   -- agencia a verificar
DECLARE @PaisId INT = 1;        -- pais de la agencia (agenciaPaisId)
DECLARE @FechaInicio DATETIME = '2026-11-01';
DECLARE @FechaFin DATETIME = '2026-12-01';

-- 1) Logica del Dashboard
SELECT SUM(v.ventaImporteVenta) AS totalDashboard
FROM venta v
INNER JOIN agencia a ON v.ventaUsuarioAgenciaId = a.agenciaId
WHERE v.ventaEstadoId = 'V'
  AND v.ventaCreadoFecha >= @FechaInicio
  AND v.ventaCreadoFecha < @FechaFin
  AND a.agenciaId = @AgenciaId
  AND a.agenciaPaisId = @PaisId;

-- 2) Reporte mensual por agencia (columna importe debe ser igual a totalDashboard)
EXEC [euroamer_admin_2008].[VentasAgenciaMensuales_Obtener]
    @pPAIS_Id = @PaisId,
    @pSituacion_Id = '0',
    @pAnio = 2026,
    @pTipoReporte = 1,
    @pAgenciaId = @AgenciaId,
    @pPromotorId = 0,
    @pMes = 11;
*/
