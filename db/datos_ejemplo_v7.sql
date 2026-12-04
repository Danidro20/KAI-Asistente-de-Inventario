-- =====================================================================
-- DATOS DE EJEMPLO (base v6 ampliada con prerrequisitos para v7)
-- Ejecutar en una base recién creada (los IDs de ventas y compras empiezan en 1).
-- Todos los nombres, NIT, precios y fechas son inventados.
-- Contraseña de prueba de los usuarios 'laura' y 'pedro':  Ejemplo-2026
-- =====================================================================

-- Ayuda para escribir menos: devuelve el id de una presentación por SKU y nombre
CREATE FUNCTION pg_temp.pres(p_sku VARCHAR, p_nombre VARCHAR) RETURNS INT
LANGUAGE sql AS $$ SELECT id_presentacion FROM presentacion WHERE sku = p_sku AND nombre = p_nombre $$;

-- ---------- Locales, personal y accesos ----------
INSERT INTO local (nombre_local, direccion_local) VALUES
 ('Principal',      'Calle 1 # 2-3'),      -- id_local = 1
 ('Sucursal Norte', 'Calle 9 # 8-7');      -- id_local = 2

-- Se conservan id 1 (Laura) y id 2 (Pedro) para no alterar las ventas V1-V6 existentes,
-- y se agregan trabajadores adicionales (ids 3 a 5) asignados a los locales 1 y 2.
INSERT INTO trabajador (nombre, apellido, cedula, celular, correo_personal, nivel_administrativo, id_local) VALUES
 ('Laura',   'Dueña',    '1000000001', '3001112233', 'laura@ejemplo.co', 'A', 1),
 ('Pedro',   'Empleado', '1000000002', '3004445566', 'pedro@ejemplo.co', 'E', 1),
 ('Camila',  'Rojas',    '1000000003', '3007778899', 'camila@ejemplo.co', 'E', 2),
 ('Andrés',  'Vargas',   '1000000004', '3008889900', 'andres@ejemplo.co', 'E', 2),
 ('Sofía',   'Mendoza',  '1000000005', '3009990011', 'sofia@ejemplo.co',  'A', 2);

INSERT INTO usuario (id_persona, nombre_usuario, clave_hash) VALUES
 (1, 'laura', '$2b$12$uO8oVleJVmIuamrr/83HkeuNECY8hc936ahtkawOG1f0xg.p/NVhO'),
 (2, 'pedro', '$2b$12$uO8oVleJVmIuamrr/83HkeuNECY8hc936ahtkawOG1f0xg.p/NVhO');

-- ---------- Distribuidores y sus contactos ----------
INSERT INTO distribuidor (nit, razon_social, correo_empresa, dias_credito) VALUES
 ('900111222-1', 'Pinturas del Valle SAS',   'ventas@pinturasdelvalle.co',   30),
 ('900333444-5', 'Eléctricos Andina SA',     'pedidos@electricosandina.co',  45),
 ('900555666-7', 'Grifería Nacional SAS',    'ventas@griferianacional.co',   30),
 ('890900112-3', 'Ferretería Central Ltda',  'compras@ferreteriacentral.co', 30),
 ('900214550-7', 'Aceros y Perfiles SAS',    'ventas@acerosyperfiles.co',    45),
 ('860005112-9', 'Cemento y Obra SA',        'despachos@cementoyobra.co',    30),
 ('900554321-0', 'Suministros Industriales', 'contacto@suministrosind.co',   15);
-- (el distribuidor 'SIN-NIT' para proveedores informales ya viene creado)

INSERT INTO proveedor (nombre, apellido, celular, nit_empresa, rol) VALUES
 ('Ana',    'Mora',    '3017654321', '900111222-1', 'Asesora comercial'),
 ('Luis',   'Rey',     '3020000000', '900333444-5', 'Vendedor'),
 ('Pedro',  'Gómez',   '3035550000', 'SIN-NIT',     'Surtidor informal'),
 ('Diana',  'Herrera', '3041112233', '890900112-3', 'Ejecutiva de cuenta'),
 ('Carlos', 'Pineda',  '3052223344', '900214550-7', 'Asesor comercial'),
 ('Martha', 'Castillo','3063334455', '860005112-9', 'Coordinadora de ventas'),
 ('Jorge',  'Nieto',   '3074445566', '900554321-0', 'Vendedor');

-- ---------- Clientes (el #1, consumidor final, ya existe) ----------
INSERT INTO cliente (tipo, cupo_credito) VALUES
 ('N', 500000),   -- id 2
 ('E', 0),        -- id 3
 ('N', 300000),   -- id 4
 ('N', 200000),   -- id 5
 ('E', 1500000);  -- id 6

INSERT INTO cliente_persona_n (id_cliente, nombre, apellido, tipo_documento, num_identificacion, celular) VALUES
 (2, 'Carlos', 'Ruiz',  'CC', '1020304050', '3101234567'),
 (4, 'Lucía',  'Pérez', 'CC', '1020304051', '3112345678'),
 (5, 'Mateo',  'López', 'CC', '1020304052', '3123456789');

INSERT INTO cliente_empresa (id_cliente, nit_cliente, razon_social, telefono, correo_empresarial, direccion_empresarial, ciudad) VALUES
 (3, '800555666-1', 'Constructora Sabana SAS', '3109998877', 'compras@sabana.co',  'Cra 5 # 6-7',   'Bogotá'),
 (6, '800777888-2', 'Obras y Proyectos SA',    '3134445566', 'gerencia@obraspro.co','Av. 15 # 20-30','Chía');

-- ---------- Productos y presentaciones ----------
INSERT INTO producto (sku, nombre_producto, marca_producto, categoria_producto, unidad_base, contenido_envase, garantia_dias, garantia_defecto_fabrica) VALUES
 ('VIN-BL',  'Vinilo blanco tipo 1', 'Pintuco',   'Pinturas',    'galon', 1,   NULL, FALSE),
 ('CAB-12R', 'Cable #12 rojo',       'Procables', 'Eléctrico',   'm',     100, NULL, FALSE),
 ('TOR-1',   'Tornillo 1 pulgada',   'Generico',  'Tornillería', 'und',   1,   NULL, FALSE),
 ('THI-1',   'Thinner',              'Generico',  'Solventes',   'l',     1,   NULL, FALSE),
 ('GRI-1',   'Grifo lavamanos',      'Grival',    'Grifería',    'und',   1,   60,   TRUE);

INSERT INTO presentacion (sku, nombre, cantidad_base, precio_venta, para_venta, para_compra) VALUES
 ('VIN-BL',  '1/8 galón',        0.125, 20000,  TRUE, FALSE),
 ('VIN-BL',  '1/4 galón',        0.25,  37500,  TRUE, FALSE),
 ('VIN-BL',  '1/2 galón',        0.5,   70000,  TRUE, FALSE),
 ('VIN-BL',  'galón',            1,     120000, TRUE, TRUE),
 ('VIN-BL',  'caneca 5 galones', 5,     500000, TRUE, TRUE),
 ('CAB-12R', 'metro',            1,     2500,   TRUE, FALSE),
 ('CAB-12R', 'rollo 100 m',      100,   200000, TRUE, TRUE),
 ('TOR-1',   'unidad',           1,     150,    TRUE, FALSE),
 ('TOR-1',   'caja x 500',       500,   50000,  TRUE, TRUE),
 ('THI-1',   'litro',            1,     9000,   TRUE, TRUE),
 ('THI-1',   'botella 2.2 l',    2.2,   18000,  TRUE, FALSE),
 ('GRI-1',   'unidad',           1,     50000,  TRUE, TRUE);

-- ---------- Compras (suben el stock y calculan el costo promedio solos) ----------
INSERT INTO factura_proveedor (numero_factura, cc_nit_emisor, cc_nit_adquiriente, fecha_emision, fecha_vencimiento, recepcion_mercancia, total_f_p, prioridad) VALUES
 ('F-100', '900111222-1', '900999000-1', '2026-11-01', '2026-12-01', '2026-11-01', 1000000, 1),
 ('F-205', '900333444-5', '900999000-1', '2026-11-01', '2026-12-16', '2026-11-01',  320000, 3),
 ('F-300', '900555666-7', '900999000-1', '2026-11-02', '2026-12-02', '2026-11-02',  300000, 2);

INSERT INTO compra (id_local, id_factura_prov, fecha_compra) VALUES (1, 1, '2026-11-01');
INSERT INTO compra_producto VALUES (1, pg_temp.pres('VIN-BL','caneca 5 galones'), 4, 250000);

INSERT INTO compra (id_local, id_factura_prov, fecha_compra) VALUES (1, 2, '2026-11-01');
INSERT INTO compra_producto VALUES (2, pg_temp.pres('CAB-12R','rollo 100 m'), 2, 120000),
                                   (2, pg_temp.pres('TOR-1','caja x 500'),    2, 40000);

INSERT INTO compra (id_local, id_factura_prov, fecha_compra) VALUES (1, 3, '2026-11-02');
INSERT INTO compra_producto VALUES (3, pg_temp.pres('GRI-1','unidad'), 10, 30000);

INSERT INTO compra (id_local, id_proveedor, fecha_compra) VALUES (1, 3, '2026-11-02');
INSERT INTO compra_producto VALUES (4, pg_temp.pres('THI-1','litro'), 20, 6000);

-- Pagos a proveedores (abonos a una misma factura)
INSERT INTO abono_factura_proveedor (id_factura_prov, fecha_abono, valor, medio_pago) VALUES
 (1, '2026-11-05', 400000, 'transferencia'),
 (3, '2026-11-06', 150000, 'efectivo');

-- Mínimos de inventario que define la dueña (por local)
UPDATE producto_local SET stock_minimo = 5   WHERE sku = 'VIN-BL'  AND id_local = 1;
UPDATE producto_local SET stock_minimo = 100 WHERE sku = 'CAB-12R' AND id_local = 1;
UPDATE producto_local SET stock_minimo = 3   WHERE sku = 'GRI-1'   AND id_local = 1;

-- ---------- Ventas (el precio y el costo de cada línea los pone el sistema) ----------
INSERT INTO venta (id_local, id_trabajador, fecha_venta) VALUES (1, 1, '2026-11-05 09:00');
INSERT INTO venta_producto (id_venta, id_presentacion, cantidad_venta) VALUES (1, pg_temp.pres('VIN-BL','1/4 galón'), 4);
SELECT cerrar_venta(1);

INSERT INTO venta (id_local, id_cliente, id_trabajador, fecha_venta, es_credito, fecha_limite_pago)
VALUES (1, 2, 1, '2026-11-05 10:00', TRUE, '2026-11-25');
INSERT INTO venta_producto (id_venta, id_presentacion, cantidad_venta) VALUES (2, pg_temp.pres('VIN-BL','galón'), 2);
SELECT cerrar_venta(2);
INSERT INTO abono_venta (id_venta, fecha_abono, valor, medio_pago) VALUES (2, '2026-11-05', 100000, 'EFECTIVO');

INSERT INTO venta (id_local, id_cliente, id_trabajador, fecha_venta, medio_pago)
VALUES (1, 2, 2, '2026-11-05 12:00', 'TRANSFERENCIA');
INSERT INTO venta_producto (id_venta, id_presentacion, cantidad_venta) VALUES (3, pg_temp.pres('GRI-1','unidad'), 2);
SELECT cerrar_venta(3);

INSERT INTO venta (id_local, id_cliente, id_trabajador, fecha_venta, medio_pago)
VALUES (1, 3, 1, '2026-11-06 11:00', 'TRANSFERENCIA');
INSERT INTO venta_producto (id_venta, id_presentacion, cantidad_venta) VALUES
 (4, pg_temp.pres('CAB-12R','rollo 100 m'), 1),
 (4, pg_temp.pres('TOR-1','unidad'), 200);
SELECT cerrar_venta(4);

INSERT INTO venta (id_local, id_trabajador, fecha_venta) VALUES (1, 2, '2026-11-07 15:00');
INSERT INTO venta_producto (id_venta, id_presentacion, cantidad_venta) VALUES
 (5, pg_temp.pres('CAB-12R','metro'), 7.5),
 (5, pg_temp.pres('THI-1','botella 2.2 l'), 2);
SELECT cerrar_venta(5);

INSERT INTO abono_venta (id_venta, fecha_abono, valor, medio_pago) VALUES (2, '2026-11-08', 140000, 'TRANSFERENCIA');

INSERT INTO factura_electronica (id_factura, id_venta, cufe, fecha_generacion, cc_nit_f_e, cliente, telefono, direccion, ciudad,
                                 estado_dian, fecha_envio_cliente, total_a_pagar)
VALUES ('FE-0001', 3, 'CUFE-EJEMPLO-0001', '2026-11-05', '1020304050', 'Carlos Ruiz', '3101234567', 'Calle 10 # 5-5', 'Bogotá',
        'APROBADA', '2026-11-05 12:30', 100000);

-- ---------- Devoluciones y garantías ----------
INSERT INTO devolucion_venta (id_venta, id_local, id_trabajador, fecha_devolucion, motivo, medio_pago)
VALUES (1, 1, 1, '2026-11-09 10:00', 'EQUIVOCACION', 'EFECTIVO');
INSERT INTO devolucion_venta_producto (id_devolucion, id_presentacion, cantidad)
VALUES (1, pg_temp.pres('VIN-BL','1/4 galón'), 2);

INSERT INTO devolucion_venta (id_venta, id_local, id_trabajador, fecha_devolucion, motivo, medio_pago)
VALUES (3, 1, 1, '2026-11-09 11:00', 'GARANTIA', 'TRANSFERENCIA');
INSERT INTO devolucion_venta_producto (id_devolucion, id_presentacion, cantidad, nit_distribuidor, descripcion_defecto)
VALUES (2, pg_temp.pres('GRI-1','unidad'), 1, '900555666-7', 'grifo sin rosca');

-- ---------- Catálogos de distribuidores ----------
INSERT INTO catalogo_item (nit_empresa, nombre_catalogo, presentacion, sku) VALUES
 ('900111222-1', 'VINILO TIPO 1 BLANCO', 'galón', 'VIN-BL'),
 ('900333444-5', 'VINILO BLANCO T1',     'galón', 'VIN-BL'),
 ('900333444-5', 'CABLE THW 12 ROJO',    'rollo 100 m', NULL);
INSERT INTO catalogo_precio (id_item, fecha_vigencia, precio) VALUES
 (1, '2026-09-01', 58000), (1, '2026-10-01', 60000),
 (2, '2026-10-15', 57500),
 (3, '2026-10-15', 118000);

-- ---------- Código de autorización y una venta anulada ----------
SELECT cambiar_codigo_anulacion('Anular-2026');

INSERT INTO venta (id_local, id_cliente, id_trabajador, fecha_venta) VALUES (1, 3, 2, '2026-11-09 16:00');
INSERT INTO venta_producto (id_venta, id_presentacion, cantidad_venta) VALUES (6, pg_temp.pres('TOR-1','caja x 500'), 1);
SELECT cerrar_venta(6);
SELECT anular_venta(6, 'Se registró al cliente equivocado', 1);