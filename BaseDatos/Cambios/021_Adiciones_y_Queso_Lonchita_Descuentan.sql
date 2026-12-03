/* =============================================================
   021 - ADICIONES Y QUESO LONCHITA QUE NO DESCONTABAN
   Yesenia Quejada Rojas - Claude — 02/12/2026

   Revisado en el hosting (ventas de los últimos 6 días):
   1. Las adiciones "Queso mozzarella", "Ensalada" y "Papas" se cobran
      (4.000 / 4.000 / 7.000) pero no tienen insumo: no bajaba nada.
      La base ya no tiene insumos de mozzarella, ensalada ni papa
      acompañante. Se crean (stock 0, sin mínimo, para no llenar la
      lista de compras) y se enlazan a la adición:
        Queso mozzarella -> QMOZ  (porción), 3 por adición
        Ensalada         -> ENSAL (porción), 1 por adición
        Papas            -> PAPAAC (porción), 1 por adición
      Son las mismas cantidades de la carga inicial. Hasta contarlos,
      el stock queda en negativo (indica lo que falta por contar).
   2. Las recetas de chuzo, lomo y churrasco descontaban 0,1 del bloque
      de queso lonchita (QLON), pero en la nevera se cuentan y se sacan
      lonchas (QLONU, el mismo que usan las salidas). Se pasan a 1 loncha
      de QLONU. Solo cambia las recetas que tenían exactamente 0,1 de
      QLON; el bloque queda como estaba.

   No cambia ventas ni stock existentes. Se puede ejecutar más de una vez.
   ============================================================= */
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRANSACTION;

/* ---------- 1. Insumos para las adiciones ---------- */
DECLARE @Cat INT = ISNULL((SELECT TOP 1 IdCategoria FROM INSUMO WHERE Codigo = 'TOCI'),
                          (SELECT TOP 1 IdCategoria FROM INSUMO ORDER BY IdInsumo));

INSERT INTO INSUMO (Codigo, Nombre, IdCategoria, UnidadMedida, StockMinimo, CostoUnitario, Activo)
SELECT v.Codigo, v.Nombre, @Cat, 'PORC', 0, 0, 1
FROM (VALUES ('QMOZ',   'Queso mozzarella (porción)'),
             ('ENSAL',  'Ensalada (porción)'),
             ('PAPAAC', 'Papa acompañante (porción)')) v(Codigo, Nombre)
WHERE @Cat IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM INSUMO x WHERE x.Codigo = v.Codigo);
PRINT 'Insumos creados: ' + CAST(@@ROWCOUNT AS VARCHAR(10));

INSERT INTO INSUMO_SEDE (IdSede, IdInsumo, Stock)
SELECT s.IdSede, i.IdInsumo, 0
FROM SEDE s CROSS JOIN INSUMO i
WHERE i.Codigo IN ('QMOZ', 'ENSAL', 'PAPAAC')
  AND NOT EXISTS (SELECT 1 FROM INSUMO_SEDE x WHERE x.IdSede = s.IdSede AND x.IdInsumo = i.IdInsumo);

/* ---------- 2. Enlazar las adiciones (solo las que no tienen insumo) ---------- */
UPDATE m SET IdInsumo = i.IdInsumo, Cantidad = v.Cantidad
FROM MODIFICADOR m
INNER JOIN (VALUES ('Queso mozzarella', 'QMOZ', 3), ('Ensalada', 'ENSAL', 1), ('Papas', 'PAPAAC', 1)) v(Nombre, Codigo, Cantidad)
        ON v.Nombre = m.Nombre
INNER JOIN INSUMO i ON i.Codigo = v.Codigo
WHERE m.Grupo = 'Adiciones' AND m.IdInsumo IS NULL;
PRINT 'Adiciones enlazadas: ' + CAST(@@ROWCOUNT AS VARCHAR(10));

/* ---------- 3. Queso lonchita: las recetas descuentan lonchas (QLONU) ---------- */
DECLARE @Bloque INT = (SELECT IdInsumo FROM INSUMO WHERE Codigo = 'QLON');
DECLARE @Loncha INT = (SELECT IdInsumo FROM INSUMO WHERE Codigo = 'QLONU');
IF @Bloque IS NOT NULL AND @Loncha IS NOT NULL
BEGIN
    UPDATE r SET IdInsumo = @Loncha, Cantidad = 1
    FROM RECETA r
    WHERE r.IdInsumo = @Bloque AND r.Cantidad = 0.1
      AND NOT EXISTS (SELECT 1 FROM RECETA y WHERE y.IdProducto = r.IdProducto AND y.IdInsumo = @Loncha);
    PRINT 'Recetas de queso lonchita pasadas a lonchas: ' + CAST(@@ROWCOUNT AS VARCHAR(10));
END
ELSE PRINT 'No se encontró QLON o QLONU; no se cambian las recetas del queso lonchita.';

COMMIT TRANSACTION;

SELECT m.Nombre AS Adicion, i.Codigo, m.Cantidad FROM MODIFICADOR m
LEFT JOIN INSUMO i ON i.IdInsumo = m.IdInsumo
WHERE m.Grupo = 'Adiciones' ORDER BY m.Nombre;
SELECT p.Nombre AS Producto, i.Codigo, r.Cantidad FROM RECETA r
INNER JOIN PRODUCTO_MENU p ON p.IdProducto = r.IdProducto
INNER JOIN INSUMO i ON i.IdInsumo = r.IdInsumo
WHERE i.Codigo IN ('QLON', 'QLONU') ORDER BY p.Nombre;
