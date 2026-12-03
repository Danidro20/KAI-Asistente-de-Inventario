-- ============================================================================
-- Base de datos de prueba coherente para Ferretería App (ferreteria_beta)
-- Generada con datos realistas alineados con datos_modelo_a_ferreteria.csv
-- ============================================================================

-- 1. Roles de aplicación (coinciden con .streamlit/secrets.toml)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_empleado') THEN
        CREATE ROLE app_empleado LOGIN PASSWORD 'K&TAS@LPU';
    ELSE
        ALTER ROLE app_empleado WITH LOGIN PASSWORD 'K&TAS@LPU';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_admin') THEN
        CREATE ROLE app_admin LOGIN PASSWORD 'P4-Z{&X,KQU8DQ{H8';
    ELSE
        ALTER ROLE app_admin WITH LOGIN PASSWORD 'P4-Z{&X,KQU8DQ{H8';
    END IF;
END $$;

DROP DATABASE IF EXISTS ferreteria_beta;
CREATE DATABASE ferreteria_beta OWNER app_admin ENCODING 'UTF8';
\connect ferreteria_beta

-- ============================================================================
-- 2. Tablas del sistema
-- ============================================================================

CREATE TABLE local (
    id_local INTEGER PRIMARY KEY,
    nombre TEXT NOT NULL,
    direccion TEXT NOT NULL,
    telefono TEXT NOT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE trabajador (
    id_persona SERIAL PRIMARY KEY,
    nombre TEXT NOT NULL,
    documento TEXT UNIQUE NOT NULL,
    cargo TEXT NOT NULL,
    nivel_administrativo CHAR(1) NOT NULL CHECK (nivel_administrativo IN ('A', 'E')),
    id_local INTEGER NOT NULL REFERENCES local(id_local),
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE usuario (
    id_usuario SERIAL PRIMARY KEY,
    id_persona INTEGER UNIQUE NOT NULL REFERENCES trabajador(id_persona) ON DELETE CASCADE,
    nombre_usuario TEXT UNIQUE NOT NULL,
    clave_hash TEXT NOT NULL
);

CREATE TABLE cliente (
    id_cliente SERIAL PRIMARY KEY,
    nombre TEXT NOT NULL,
    documento TEXT,
    tipo TEXT NOT NULL,
    telefono TEXT
);

CREATE TABLE distribuidor (
    id_distribuidor SERIAL PRIMARY KEY,
    nombre TEXT NOT NULL,
    nit TEXT UNIQUE NOT NULL,
    telefono TEXT NOT NULL
);

CREATE TABLE producto (
    id_producto SERIAL PRIMARY KEY,
    sku TEXT UNIQUE NOT NULL,
    nombre TEXT NOT NULL,
    categoria TEXT NOT NULL,
    unidad_base TEXT NOT NULL,
    precio_unitario_base NUMERIC(12, 2) NOT NULL CHECK (precio_unitario_base > 0),
    costo_unitario_base NUMERIC(12, 2) NOT NULL CHECK (costo_unitario_base > 0)
);

CREATE TABLE producto_distribuidor (
    id_producto INTEGER NOT NULL REFERENCES producto(id_producto) ON DELETE CASCADE,
    id_distribuidor INTEGER NOT NULL REFERENCES distribuidor(id_distribuidor) ON DELETE CASCADE,
    PRIMARY KEY (id_producto, id_distribuidor)
);

CREATE TABLE presentacion (
    id_presentacion SERIAL PRIMARY KEY,
    id_producto INTEGER NOT NULL REFERENCES producto(id_producto) ON DELETE CASCADE,
    sku TEXT UNIQUE NOT NULL,
    nombre TEXT NOT NULL,
    factor_base NUMERIC(10, 3) NOT NULL DEFAULT 1.0 CHECK (factor_base > 0),
    precio_venta NUMERIC(12, 2) NOT NULL CHECK (precio_venta > 0),
    costo_compra NUMERIC(12, 2) NOT NULL CHECK (costo_compra > 0),
    para_venta BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE inventario (
    id_inventario SERIAL PRIMARY KEY,
    id_local INTEGER NOT NULL REFERENCES local(id_local) ON DELETE CASCADE,
    id_producto INTEGER NOT NULL REFERENCES producto(id_producto) ON DELETE CASCADE,
    stock_actual NUMERIC(12, 2) NOT NULL CHECK (stock_actual >= 0),
    stock_minimo NUMERIC(12, 2) NOT NULL CHECK (stock_minimo >= 0),
    ultima_actualizacion TIMESTAMP NOT NULL DEFAULT NOW(),
    UNIQUE (id_local, id_producto)
);

CREATE TABLE venta (
    id_venta SERIAL PRIMARY KEY,
    fecha TIMESTAMP NOT NULL,
    id_local INTEGER NOT NULL REFERENCES local(id_local),
    id_cliente INTEGER NOT NULL REFERENCES cliente(id_cliente),
    id_trabajador INTEGER NOT NULL REFERENCES trabajador(id_persona),
    metodo_pago TEXT NOT NULL CHECK (metodo_pago IN ('Efectivo', 'Tarjeta', 'Transferencia', 'Crédito')),
    total NUMERIC(14, 2) NOT NULL CHECK (total >= 0)
);

CREATE TABLE detalle_venta (
    id_detalle SERIAL PRIMARY KEY,
    id_venta INTEGER NOT NULL REFERENCES venta(id_venta) ON DELETE CASCADE,
    id_presentacion INTEGER NOT NULL REFERENCES presentacion(id_presentacion),
    cantidad NUMERIC(12, 2) NOT NULL CHECK (cantidad > 0),
    precio_unitario NUMERIC(12, 2) NOT NULL CHECK (precio_unitario > 0),
    costo_unitario NUMERIC(12, 2) NOT NULL CHECK (costo_unitario > 0)
);

CREATE TABLE gasto_operativo (
    id_gasto SERIAL PRIMARY KEY,
    fecha DATE NOT NULL,
    id_local INTEGER NOT NULL REFERENCES local(id_local),
    concepto TEXT NOT NULL,
    monto NUMERIC(14, 2) NOT NULL CHECK (monto >= 0)
);

CREATE TABLE cierre_caja (
    id_cierre SERIAL PRIMARY KEY,
    fecha DATE NOT NULL,
    id_local INTEGER NOT NULL REFERENCES local(id_local),
    id_trabajador INTEGER NOT NULL REFERENCES trabajador(id_persona),
    efectivo_contado NUMERIC(14, 2) NOT NULL,
    total_sistema NUMERIC(14, 2) NOT NULL,
    diferencia NUMERIC(14, 2) NOT NULL,
    observacion TEXT,
    creado_en TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE historico_demanda_mensual (
    id_registro SERIAL PRIMARY KEY,
    id_producto INTEGER NOT NULL REFERENCES producto(id_producto) ON DELETE CASCADE,
    id_local INTEGER NOT NULL REFERENCES local(id_local) ON DELETE CASCADE,
    mes DATE NOT NULL,
    num_mes INTEGER NOT NULL,
    y_unidades_vendidas NUMERIC(12, 3) NOT NULL CHECK (y_unidades_vendidas > 0),
    x_precio_unitario_base NUMERIC(12, 2) NOT NULL CHECK (x_precio_unitario_base > 0),
    x_margen_relativo NUMERIC(8, 4) NOT NULL,
    x_stock_inicio_mes NUMERIC(12, 2) NOT NULL CHECK (x_stock_inicio_mes > 0),
    x_stock_minimo NUMERIC(12, 2) NOT NULL CHECK (x_stock_minimo >= 0),
    UNIQUE (id_producto, id_local, mes)
);

-- ============================================================================
-- 3. Datos maestros: Locales, Trabajadores, Usuarios, Clientes, Distribuidores
-- ============================================================================
INSERT INTO local (id_local, nombre, direccion, telefono) VALUES (1, 'Sede Norte - Principal', 'Cra. 15 # 112-40, Zona Norte', '601-555-0101');
INSERT INTO local (id_local, nombre, direccion, telefono) VALUES (2, 'Sede Sur - Bodega', 'Av. 68 # 24-18 Sur, Zona Industrial', '601-555-0202');

INSERT INTO trabajador (id_persona, nombre, documento, cargo, nivel_administrativo, id_local, activo) VALUES
    (1, 'Laura Valderrama', '1020456789', 'Administradora General', 'A', 1, TRUE),
    (2, 'Pedro Ramírez', '1032987654', 'Vendedor / Cajero', 'E', 1, TRUE),
    (3, 'Sofía Torres', '1019334455', 'Auxiliar de Bodega y Caja', 'E', 2, TRUE),
    (4, 'Carlos Méndez', '1015223344', 'Vendedor (Inactivo)', 'E', 2, FALSE),
    (5, 'Daniel Castillo', '1026778899', 'Vendedor / Asesor Técnico', 'E', 1, TRUE);
SELECT setval(pg_get_serial_sequence('trabajador', 'id_persona'), 5);
INSERT INTO usuario (id_persona, nombre_usuario, clave_hash) VALUES
    (1, 'laura', '$2b$10$MgVKHaTm0MDcFzIiyYekKOcXCLoUX86a.WfE6GUQJxpSk2Q2Fwdfi'),
    (2, 'pedro', '$2b$10$vydsWQNTKwpAv6ccAyShRuEtA0cK1MIzZUMpYS8SMd1HSb4yMeWOu'),
    (3, 'sofia', '$2b$10$jibXWgLqTkoJVyBfH2vLte9KoOnhwdll/mdU5fX98RW0dPhaixuem'),
    (4, 'carlos', '$2b$10$yUjhqJ5cN0f.8mokTnLUBeGx80Dq5YvZlXCr5WmSPgWAw7Mo0ZrYm'),
    (5, 'daniel', '$2b$10$6KIeR//hyw8kaX9Ll/TLIetRIWyGOqpyMBTEioSdKivdzyP4akbXO');

INSERT INTO cliente (nombre, documento, tipo, telefono) VALUES
    ('Cliente Mostrador', '222222222222', 'Mostrador / Contado', '300-000-0000'),
    ('Jairo Castro (Maestro de Obra)', '79451230', 'Frecuente / Maestro de Obra', '310-445-8899'),
    ('Constructora Andina S.A.S.', '900451230-1', 'Empresa / Crédito 30 días', '601-742-1100'),
    ('Remodelaciones El Roble Ltda.', '901128940-4', 'Mayorista / Contratista', '315-889-2030');

INSERT INTO distribuidor (id_distribuidor, nombre, nit, telefono) VALUES
    (1, 'Distribuidora Pintuco & Acabados S.A.', '890900112-3', '601-320-1100'),
    (2, 'Materiales & Cementos del Centro S.A.S.', '900214550-7', '601-410-2200'),
    (3, 'Tuberías y Griferías Pavco Andina', '860005112-9', '601-780-3300'),
    (4, 'FerreMayoristas Industriales Ltda.', '900554321-0', '601-520-4400');
SELECT setval(pg_get_serial_sequence('distribuidor', 'id_distribuidor'), 4);

-- ============================================================================
-- 4. Productos, relaciones con distribuidores y presentaciones de venta
-- ============================================================================
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (1, 'PIN-VIN01', 'Vinilo Tipo 1 Blanco', 'Pinturas', 'Galón', 74475.97, 47538.01);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (1, 1);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (1, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (1, 2);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (1, 1, 'PIN-VIN01-P1', 'Vinilo Tipo 1 Blanco - Galón (Base)', 1.000, 74475.97, 47538.01, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (2, 1, 'PIN-VIN01-P2', 'Vinilo Tipo 1 Blanco - Cuarto de Galón', 0.250, 18618.99, 11884.50, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (3, 1, 'PIN-VIN01-P3', 'Vinilo Tipo 1 Blanco - Cuñete 5 Galones', 5.000, 350037.06, 237690.05, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (2, 'PIN-ESM02', 'Esmalte Sintético Negro', 'Pinturas', 'Galón', 73787.95, 52588.67);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (2, 1);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (2, 4);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (4, 2, 'PIN-ESM02-P1', 'Esmalte Sintético Negro - Galón (Base)', 1.000, 73787.95, 52588.67, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (5, 2, 'PIN-ESM02-P2', 'Esmalte Sintético Negro - Cuarto de Galón', 0.250, 18446.99, 13147.17, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (6, 2, 'PIN-ESM02-P3', 'Esmalte Sintético Negro - Octavo', 0.125, 9223.49, 6573.58, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (3, 'PIN-ROD03', 'Rodillo Felpa 9 Pulgadas', 'Pinturas', 'Unidad', 14283.54, 7584.56);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (3, 1);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (3, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (3, 2);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (3, 3);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (7, 3, 'PIN-ROD03-P1', 'Rodillo Felpa 9 Pulgadas - Rodillo Felpa 9 Pulgadas (Unidad)', 1.000, 14283.54, 7584.56, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (4, 'PIN-BRO04', 'Brocha Cerda Natural 3 Pulg', 'Pinturas', 'Unidad', 8965.07, 5244.57);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (4, 1);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (4, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (4, 2);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (8, 4, 'PIN-BRO04-P1', 'Brocha Cerda Natural 3 Pulg - Brocha Cerda Natural 3 Pulg (Unidad)', 1.000, 8965.07, 5244.57, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (5, 'CON-CEM01', 'Cemento Gris Uso General', 'Construcción', 'Kilo', 880.68, 614.98);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (5, 2);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (5, 4);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (9, 5, 'CON-CEM01-P1', 'Cemento Gris Uso General - Kilo al Detal', 1.000, 880.68, 614.98, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (10, 5, 'CON-CEM01-P2', 'Cemento Gris Uso General - Bulto 50 kg', 50.000, 41391.96, 30749.00, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (6, 'CON-EST02', 'Estuco Plástico Interior', 'Construcción', 'Cuñete', 25380.67, 19703.01);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (6, 2);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (6, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (6, 1);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (11, 6, 'CON-EST02-P1', 'Estuco Plástico Interior - Cuñete 5 Gal', 1.000, 25380.67, 19703.01, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (12, 6, 'CON-EST02-P2', 'Estuco Plástico Interior - Galón', 0.250, 6345.17, 4925.75, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (13, 6, 'CON-EST02-P3', 'Estuco Plástico Interior - Medio Cuñete', 0.500, 12690.33, 9851.50, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (7, 'CON-PEG03', 'Pegante Cerámico Blanco', 'Construcción', 'Kilo', 1420.64, 935.63);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (7, 2);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (7, 4);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (14, 7, 'CON-PEG03-P1', 'Pegante Cerámico Blanco - Kilo al Detal', 1.000, 1420.64, 935.63, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (15, 7, 'CON-PEG03-P2', 'Pegante Cerámico Blanco - Saco 25 kg', 25.000, 33385.04, 23390.75, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (8, 'CON-VAR04', 'Varilla Corrugada 1/2 Pulg', 'Construcción', 'Unidad (6m)', 5397.39, 4139.26);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (8, 2);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (16, 8, 'CON-VAR04-P1', 'Varilla Corrugada 1/2 Pulg - Varilla 6m', 1.000, 5397.39, 4139.26, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (17, 8, 'CON-VAR04-P2', 'Varilla Corrugada 1/2 Pulg - Atado x10 Varillas', 10.000, 50735.47, 41392.60, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (9, 'PLO-TUB01', 'Tubo PVC Presión 1/2 Pulg', 'Plomería', 'Tubo (6m)', 3126.26, 2351.57);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (9, 3);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (9, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (9, 2);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (18, 9, 'PLO-TUB01-P1', 'Tubo PVC Presión 1/2 Pulg - Tubo 6m', 1.000, 3126.26, 2351.57, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (19, 9, 'PLO-TUB01-P2', 'Tubo PVC Presión 1/2 Pulg - Medio Tubo 3m', 0.500, 1563.13, 1175.79, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (10, 'PLO-SOL02', 'Soldadura Líquida PVC 1/4', 'Plomería', 'Frasco 1/4', 23287.23, 15062.18);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (10, 3);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (10, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (10, 2);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (10, 1);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (20, 10, 'PLO-SOL02-P1', 'Soldadura Líquida PVC 1/4 - Soldadura Líquida PVC 1/4 (Frasco 1/4)', 1.000, 23287.23, 15062.18, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (11, 'PLO-GRI03', 'Grifería Lavaplatos Cromada', 'Plomería', 'Unidad', 81550.22, 61024.03);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (11, 3);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (11, 4);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (21, 11, 'PLO-GRI03-P1', 'Grifería Lavaplatos Cromada - Grifería Lavaplatos Cromada (Unidad)', 1.000, 81550.22, 61024.03, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (12, 'PLO-TEF04', 'Cinta Teflón Alta Densidad', 'Plomería', 'Rollo', 4021.53, 1845.08);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (12, 3);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (12, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (12, 2);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (12, 1);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (22, 12, 'PLO-TEF04-P1', 'Cinta Teflón Alta Densidad - Cinta Teflón Alta Densidad (Rollo)', 1.000, 4021.53, 1845.08, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (13, 'HER-MAR01', 'Martillo Uña Acero Forjado', 'Herramientas', 'Unidad', 38375.24, 24053.60);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (13, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (13, 1);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (13, 2);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (23, 13, 'HER-MAR01-P1', 'Martillo Uña Acero Forjado - Martillo Uña Acero Forjado (Unidad)', 1.000, 38375.24, 24053.60, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (14, 'HER-DES02', 'Juego Destornilladores x6', 'Herramientas', 'Juego', 39969.02, 28693.76);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (14, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (14, 1);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (24, 14, 'HER-DES02-P1', 'Juego Destornilladores x6 - Juego Destornilladores x6 (Juego)', 1.000, 39969.02, 28693.76, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (15, 'ELE-CAB01', 'Cable Encauchetado 2x12', 'Eléctricos', 'Metro', 7704.61, 4903.21);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (15, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (15, 3);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (25, 15, 'ELE-CAB01-P1', 'Cable Encauchetado 2x12 - Metro', 1.000, 7704.61, 4903.21, TRUE);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (26, 15, 'ELE-CAB01-P2', 'Cable Encauchetado 2x12 - Rollo 100m', 100.000, 724233.34, 490321.00, TRUE);
INSERT INTO producto (id_producto, sku, nombre, categoria, unidad_base, precio_unitario_base, costo_unitario_base) VALUES (16, 'ELE-TOM02', 'Tomacorriente Doble Polo Tierra', 'Eléctricos', 'Unidad', 12527.24, 8370.70);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (16, 4);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (16, 3);
INSERT INTO producto_distribuidor (id_producto, id_distribuidor) VALUES (16, 2);
INSERT INTO presentacion (id_presentacion, id_producto, sku, nombre, factor_base, precio_venta, costo_compra, para_venta) VALUES (27, 16, 'ELE-TOM02-P1', 'Tomacorriente Doble Polo Tierra - Tomacorriente Doble Polo Tierra (Unidad)', 1.000, 12527.24, 8370.70, TRUE);
SELECT setval(pg_get_serial_sequence('producto', 'id_producto'), 16);
SELECT setval(pg_get_serial_sequence('presentacion', 'id_presentacion'), 27);

-- ============================================================================
-- 5. Inventario actual por local (con alertas reales en v_por_agotarse)
-- ============================================================================
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 5, 8.00, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 6, 2594.48, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 7, 89.72, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 8, 1646.64, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 15, 2003.98, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 16, 2820.68, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 14, 2572.91, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 13, 2531.67, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 4, 1807.25, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 2, 1940.47, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 3, 2258.45, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 1, 12.00, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 11, 2837.20, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 10, 2089.65, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 12, 15.00, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (1, 9, 1327.89, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 5, 25.73, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 6, 2030.15, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 7, 331.39, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 8, 1441.21, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 15, 11.00, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 16, 2074.67, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 14, 2146.45, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 13, 9.00, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 4, 1436.55, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 2, 1807.62, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 3, 2058.12, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 1, 2009.76, 25.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 11, 6.00, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 10, 2171.72, 15.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 12, 923.55, 40.00);
INSERT INTO inventario (id_local, id_producto, stock_actual, stock_minimo) VALUES (2, 9, 1200.23, 15.00);

-- ============================================================================
-- 6. Histórico mensual de demanda (320 registros alineados con el modelo)
-- ============================================================================
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-01-01', 1, 5.309, 73817.59, 0.3654, 244.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-01-01', 1, 3.094, 66083.18, 0.1535, 151.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-01-01', 1, 21.688, 11767.30, 0.3832, 358.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-01-01', 1, 47.494, 7742.85, 0.3064, 256.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-01-01', 1, 264.350, 830.29, 0.2521, 311.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-01-01', 1, 12.451, 32257.72, 0.3924, 347.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-01-01', 1, 335.750, 1270.99, 0.2707, 395.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-01-01', 1, 37.178, 6481.87, 0.3747, 184.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-01-01', 1, 73.993, 3212.20, 0.2667, 272.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-01-01', 1, 11.177, 23511.45, 0.3699, 325.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-01-01', 1, 2.000, 81397.99, 0.2162, 212.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-01-01', 1, 99.325, 3316.44, 0.4473, 197.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-01-01', 1, 5.307, 36691.59, 0.3658, 383.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-01-01', 1, 3.553, 43918.10, 0.3385, 346.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-01-01', 1, 18.416, 6353.05, 0.2728, 104.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-01-01', 1, 21.767, 12484.63, 0.3479, 390.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-01-01', 1, 3.173, 59370.39, 0.2051, 142.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-01-01', 1, 3.550, 68853.80, 0.1911, 297.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-01-01', 1, 14.438, 13985.34, 0.4715, 298.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-01-01', 1, 18.498, 9973.97, 0.4992, 301.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-01-01', 1, 164.050, 806.64, 0.2547, 193.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-01-01', 1, 8.473, 30235.81, 0.3785, 220.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-01-01', 1, 195.331, 1342.03, 0.2923, 340.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-01-01', 1, 35.661, 5106.12, 0.2113, 216.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-01-01', 1, 79.505, 3216.49, 0.2855, 145.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-01-01', 1, 9.892, 21127.37, 0.3064, 277.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-01-01', 1, 1.820, 80692.00, 0.2110, 225.00, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-01-01', 1, 68.804, 2992.42, 0.3979, 263.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-01-01', 1, 3.805, 33385.47, 0.2701, 254.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-01-01', 1, 2.080, 38897.85, 0.2291, 172.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-01-01', 1, 25.426, 7545.57, 0.3477, 150.00, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-01-01', 1, 12.317, 15108.72, 0.4399, 105.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-02-01', 2, 5.457, 64923.88, 0.2473, 444.69, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-02-01', 2, 3.308, 85087.04, 0.3600, 295.91, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-02-01', 2, 51.537, 10643.98, 0.3145, 647.31, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-02-01', 2, 31.479, 9572.88, 0.4682, 377.51, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-02-01', 2, 326.952, 919.50, 0.3069, 384.65, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-02-01', 2, 26.660, 26492.48, 0.2975, 549.55, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-02-01', 2, 239.912, 1620.54, 0.4076, 282.25, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-02-01', 2, 89.514, 5360.58, 0.2215, 402.82, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-02-01', 2, 70.191, 3757.11, 0.4036, 302.01, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-02-01', 2, 12.750, 25079.92, 0.4004, 548.82, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-02-01', 2, 2.000, 88828.70, 0.2824, 401.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-02-01', 2, 84.742, 3705.83, 0.5116, 496.68, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-02-01', 2, 5.570, 42439.60, 0.4508, 672.69, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-02-01', 2, 3.534, 46672.79, 0.3856, 664.45, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-02-01', 2, 32.854, 7869.84, 0.3722, 443.58, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-02-01', 2, 22.613, 14107.35, 0.4094, 723.23, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-02-01', 2, 3.694, 64695.10, 0.2654, 458.83, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-02-01', 2, 2.532, 71133.14, 0.2353, 520.45, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-02-01', 2, 32.605, 11975.71, 0.3924, 585.56, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-02-01', 2, 32.989, 7880.44, 0.3638, 530.50, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-02-01', 2, 216.707, 916.28, 0.3111, 254.95, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-02-01', 2, 15.067, 26540.62, 0.2876, 506.53, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-02-01', 2, 158.440, 1651.25, 0.4092, 231.67, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-02-01', 2, 66.618, 5457.93, 0.2458, 302.34, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-02-01', 2, 84.544, 3362.33, 0.2911, 323.50, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-02-01', 2, 15.047, 20335.02, 0.2952, 460.11, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-02-01', 2, 2.000, 81403.60, 0.2660, 307.18, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-02-01', 2, 115.548, 3472.15, 0.4951, 407.20, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-02-01', 2, 3.336, 38285.94, 0.3664, 438.19, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-02-01', 2, 2.000, 48705.67, 0.3970, 385.92, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-02-01', 2, 25.117, 7507.63, 0.3849, 223.57, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-02-01', 2, 11.041, 14080.32, 0.4196, 277.68, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-03-01', 3, 5.277, 65676.49, 0.2422, 840.23, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-03-01', 3, 5.066, 65130.60, 0.1500, 662.60, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-03-01', 3, 30.044, 13237.76, 0.4276, 729.77, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-03-01', 3, 43.891, 8129.09, 0.3475, 533.03, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-03-01', 3, 403.493, 856.93, 0.2839, 474.70, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-03-01', 3, 25.374, 27892.90, 0.3052, 896.89, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-03-01', 3, 145.637, 1625.11, 0.4152, 171.34, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-03-01', 3, 95.126, 5034.18, 0.1592, 535.31, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-03-01', 3, 130.459, 4086.07, 0.4168, 430.82, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-03-01', 3, 18.776, 20869.19, 0.2956, 727.07, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-03-01', 3, 2.000, 99993.46, 0.4002, 751.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-03-01', 3, 97.942, 3907.09, 0.5448, 650.93, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-03-01', 3, 4.595, 39902.77, 0.3928, 809.12, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-03-01', 3, 5.239, 38473.80, 0.2713, 985.91, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-03-01', 3, 36.967, 6920.59, 0.2891, 627.73, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-03-01', 3, 29.564, 13736.54, 0.4067, 1048.62, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-03-01', 3, 3.401, 67849.55, 0.3202, 565.13, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-03-01', 3, 3.006, 79401.99, 0.3065, 629.92, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-03-01', 3, 24.732, 12030.76, 0.3873, 892.96, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-03-01', 3, 26.996, 10268.67, 0.5121, 580.51, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-03-01', 3, 221.207, 1010.14, 0.4072, 260.24, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-03-01', 3, 13.640, 30173.65, 0.3726, 741.46, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-03-01', 3, 207.034, 1624.50, 0.4365, 311.23, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-03-01', 3, 64.164, 5347.97, 0.2356, 390.72, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-03-01', 3, 63.217, 3143.95, 0.2407, 476.95, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-03-01', 3, 13.622, 19773.27, 0.2426, 710.06, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-03-01', 3, 2.000, 98229.86, 0.3631, 641.18, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-03-01', 3, 86.051, 3002.69, 0.4065, 383.65, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-03-01', 3, 5.352, 33119.63, 0.2699, 781.86, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-03-01', 3, 3.016, 43586.75, 0.3392, 689.92, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-03-01', 3, 31.145, 7987.80, 0.3840, 293.46, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-03-01', 3, 17.061, 12476.76, 0.3454, 575.64, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-04-01', 4, 7.876, 70165.96, 0.3308, 1239.96, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-04-01', 4, 5.712, 79911.87, 0.3232, 790.53, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-04-01', 4, 36.488, 13820.68, 0.4551, 964.73, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-04-01', 4, 44.973, 7727.71, 0.3134, 628.14, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-04-01', 4, 335.924, 804.22, 0.2515, 395.20, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-04-01', 4, 31.305, 27202.58, 0.3008, 1260.52, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-04-01', 4, 212.246, 1503.11, 0.3497, 249.70, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-04-01', 4, 71.576, 6749.66, 0.3929, 685.18, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-04-01', 4, 95.946, 3319.36, 0.3306, 601.36, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-04-01', 4, 18.124, 21828.15, 0.3268, 1095.30, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-04-01', 4, 2.272, 79327.97, 0.2391, 907.00, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-04-01', 4, 101.784, 3458.82, 0.4918, 687.99, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-04-01', 4, 6.373, 39113.38, 0.4090, 1063.53, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-04-01', 4, 5.462, 49555.52, 0.4353, 1359.67, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-04-01', 4, 38.544, 7736.24, 0.3952, 947.76, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-04-01', 4, 19.347, 12969.10, 0.3696, 1315.06, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-04-01', 4, 4.557, 62949.71, 0.2245, 651.73, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-04-01', 4, 4.253, 74801.00, 0.2762, 735.91, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-04-01', 4, 22.114, 12039.82, 0.4010, 1021.23, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-04-01', 4, 22.717, 10054.42, 0.4789, 665.52, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-04-01', 4, 282.231, 879.59, 0.3184, 332.04, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-04-01', 4, 22.276, 25315.81, 0.2625, 924.82, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-04-01', 4, 249.408, 1480.79, 0.3658, 358.19, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-04-01', 4, 55.957, 5285.56, 0.2401, 433.56, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-04-01', 4, 53.705, 3367.90, 0.3349, 543.73, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-04-01', 4, 14.016, 21325.85, 0.2945, 806.44, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-04-01', 4, 2.282, 85318.12, 0.2924, 940.18, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-04-01', 4, 94.268, 3268.98, 0.4375, 531.60, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-04-01', 4, 4.332, 36172.34, 0.3361, 943.51, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-04-01', 4, 2.968, 45072.34, 0.3744, 844.90, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-04-01', 4, 31.028, 6231.94, 0.2398, 486.31, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-04-01', 4, 19.028, 13887.34, 0.4109, 843.58, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-05-01', 5, 6.155, 76762.39, 0.3582, 1441.08, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-05-01', 5, 4.250, 81497.55, 0.3335, 902.82, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-05-01', 5, 28.645, 13607.25, 0.4620, 1069.24, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-05-01', 5, 38.096, 9062.28, 0.4327, 895.16, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-05-01', 5, 239.939, 963.58, 0.3597, 282.28, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-05-01', 5, 14.254, 28523.26, 0.3481, 1567.21, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-05-01', 5, 218.837, 1468.95, 0.3323, 257.45, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-05-01', 5, 87.544, 5607.78, 0.2900, 912.61, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-05-01', 5, 109.395, 3636.14, 0.3475, 802.41, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-05-01', 5, 17.047, 23610.05, 0.4088, 1254.17, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-05-01', 5, 3.008, 102398.73, 0.4022, 1247.73, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-05-01', 5, 98.816, 3733.37, 0.5094, 756.21, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-05-01', 5, 5.186, 37474.24, 0.3723, 1378.15, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-05-01', 5, 4.744, 42691.24, 0.3228, 1639.21, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-05-01', 5, 45.532, 7386.26, 0.3498, 1055.22, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-05-01', 5, 26.133, 13763.79, 0.3949, 1693.71, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-05-01', 5, 3.947, 60911.80, 0.2072, 918.17, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-05-01', 5, 5.063, 85702.96, 0.3724, 1063.66, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-05-01', 5, 46.069, 13770.87, 0.4717, 1345.11, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-05-01', 5, 34.050, 8555.03, 0.3774, 737.80, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-05-01', 5, 202.134, 889.87, 0.2799, 237.81, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-05-01', 5, 13.742, 26145.37, 0.2761, 1104.54, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-05-01', 5, 201.269, 1449.29, 0.3488, 236.79, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-05-01', 5, 76.315, 5038.18, 0.1756, 628.60, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-05-01', 5, 200.201, 3220.56, 0.2907, 829.03, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-05-01', 5, 14.468, 20085.38, 0.2551, 1074.42, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-05-01', 5, 2.000, 79208.77, 0.2190, 1068.90, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-05-01', 5, 90.160, 3525.61, 0.4919, 639.33, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-05-01', 5, 4.188, 33173.17, 0.2949, 1170.17, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-05-01', 5, 3.520, 37735.10, 0.2526, 1031.94, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-05-01', 5, 45.195, 6178.53, 0.2404, 713.28, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-05-01', 5, 16.099, 12198.11, 0.3196, 1120.55, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-06-01', 6, 8.097, 62760.71, 0.2216, 1562.93, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-06-01', 6, 5.886, 69273.64, 0.2334, 1210.57, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-06-01', 6, 27.955, 10945.66, 0.3308, 1140.60, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-06-01', 6, 71.534, 8572.91, 0.4051, 1218.07, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-06-01', 6, 279.941, 818.77, 0.2352, 329.34, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-06-01', 6, 12.982, 32334.28, 0.4000, 1743.96, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-06-01', 6, 289.568, 1444.53, 0.3216, 415.62, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-06-01', 6, 106.238, 6136.26, 0.3448, 1096.06, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-06-01', 6, 91.406, 4123.15, 0.4410, 1060.02, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-06-01', 6, 14.328, 22505.01, 0.3673, 1371.13, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-06-01', 6, 3.545, 101100.87, 0.4012, 1551.72, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-06-01', 6, 148.456, 3935.13, 0.5456, 810.39, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-06-01', 6, 7.730, 31971.32, 0.2694, 1636.97, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-06-01', 6, 5.766, 42538.70, 0.3298, 1809.47, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-06-01', 6, 90.540, 6761.78, 0.2864, 1338.69, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-06-01', 6, 29.056, 12345.51, 0.3607, 2000.58, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-06-01', 6, 4.122, 58849.09, 0.1846, 1155.23, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-06-01', 6, 5.764, 66313.14, 0.1708, 1167.60, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-06-01', 6, 35.468, 12255.60, 0.4005, 1565.04, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-06-01', 6, 35.493, 9243.62, 0.4437, 856.75, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-06-01', 6, 309.120, 784.12, 0.1808, 363.67, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-06-01', 6, 15.858, 30485.52, 0.3615, 1406.80, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-06-01', 6, 152.570, 1601.90, 0.4188, 302.52, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-06-01', 6, 72.169, 5084.79, 0.1804, 887.28, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-06-01', 6, 104.452, 3673.38, 0.3531, 757.83, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-06-01', 6, 13.567, 21829.81, 0.3165, 1394.95, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-06-01', 6, 2.000, 101078.07, 0.4093, 1232.90, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-06-01', 6, 93.397, 3706.10, 0.5205, 650.17, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-06-01', 6, 4.786, 34949.72, 0.3111, 1263.99, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-06-01', 6, 4.129, 45529.39, 0.3767, 1347.42, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-06-01', 6, 27.619, 8009.36, 0.3993, 754.09, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-06-01', 6, 23.677, 15013.39, 0.4327, 1353.45, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-07-01', 7, 6.885, 66395.68, 0.2633, 1785.83, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-07-01', 7, 5.043, 71355.83, 0.2594, 1393.68, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-07-01', 7, 31.106, 12229.15, 0.3924, 1528.64, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-07-01', 7, 66.664, 7891.41, 0.3454, 1497.53, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-07-01', 7, 383.691, 871.39, 0.2820, 451.40, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-07-01', 7, 40.063, 25734.31, 0.2782, 1901.97, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-07-01', 7, 339.251, 1384.80, 0.3382, 475.05, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-07-01', 7, 77.129, 5287.40, 0.2050, 1311.82, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-07-01', 7, 114.244, 3639.93, 0.3634, 1137.61, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-07-01', 7, 21.578, 19554.80, 0.2354, 1538.80, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-07-01', 7, 2.233, 100542.64, 0.3757, 1923.17, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-07-01', 7, 137.968, 3247.74, 0.4359, 878.93, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-07-01', 7, 3.715, 33894.03, 0.2815, 1751.24, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-07-01', 7, 4.928, 41991.08, 0.2995, 2166.70, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-07-01', 7, 59.181, 8017.84, 0.3871, 1431.15, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-07-01', 7, 28.900, 14864.90, 0.4397, 2297.52, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-07-01', 7, 4.587, 73155.42, 0.3618, 1398.11, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-07-01', 7, 3.074, 83249.65, 0.3341, 1284.83, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-07-01', 7, 34.041, 11701.39, 0.3531, 1611.57, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-07-01', 7, 35.427, 9107.96, 0.4163, 1072.26, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-07-01', 7, 288.618, 890.89, 0.2783, 339.55, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-07-01', 7, 11.637, 32238.30, 0.4018, 1498.94, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-07-01', 7, 151.381, 1540.55, 0.4047, 310.95, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-07-01', 7, 67.983, 6557.62, 0.3511, 907.12, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-07-01', 7, 116.023, 3200.49, 0.2665, 935.38, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-07-01', 7, 9.723, 21642.96, 0.3422, 1645.39, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-07-01', 7, 2.528, 90658.28, 0.3345, 1425.90, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-07-01', 7, 104.962, 3689.52, 0.5061, 658.77, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-07-01', 7, 6.214, 33126.74, 0.2794, 1596.20, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-07-01', 7, 5.007, 41019.64, 0.2656, 1530.29, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-07-01', 7, 43.962, 6616.70, 0.2912, 1047.47, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-07-01', 7, 20.151, 13391.50, 0.3647, 1642.78, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-08-01', 8, 7.923, 73642.58, 0.3341, 2155.94, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-08-01', 8, 7.383, 65341.60, 0.1458, 1527.64, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-08-01', 8, 44.867, 12430.71, 0.4151, 1851.54, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-08-01', 8, 42.776, 8977.31, 0.4410, 1591.87, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-08-01', 8, 213.103, 958.56, 0.3630, 250.71, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-08-01', 8, 25.788, 28328.48, 0.3239, 2084.91, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-08-01', 8, 304.592, 1606.65, 0.3955, 456.80, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-08-01', 8, 68.047, 6761.39, 0.4110, 1408.69, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-08-01', 8, 112.970, 3818.66, 0.3948, 1319.37, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-08-01', 8, 21.815, 19218.62, 0.2517, 1624.22, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-08-01', 8, 2.632, 97229.23, 0.3470, 2200.94, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-08-01', 8, 111.145, 3716.80, 0.5339, 1042.97, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-08-01', 8, 7.932, 37458.39, 0.3486, 1860.52, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-08-01', 8, 6.109, 48155.69, 0.4180, 2367.77, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-08-01', 8, 56.347, 7885.36, 0.3936, 1644.97, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-08-01', 8, 56.744, 11719.43, 0.3145, 2390.62, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-08-01', 8, 5.120, 62271.97, 0.1998, 1708.52, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-08-01', 8, 3.891, 75958.86, 0.2859, 1539.76, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-08-01', 8, 21.353, 14361.25, 0.4579, 1719.53, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-08-01', 8, 48.435, 7732.76, 0.3406, 1135.83, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-08-01', 8, 279.226, 939.97, 0.3276, 364.93, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-08-01', 8, 19.223, 24567.93, 0.2039, 1834.31, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-08-01', 8, 164.366, 1547.99, 0.3870, 357.57, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-08-01', 8, 66.321, 5387.87, 0.2315, 1165.13, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-08-01', 8, 135.527, 3202.09, 0.2693, 1097.35, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-08-01', 8, 12.756, 24446.95, 0.4095, 1782.66, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-08-01', 8, 2.361, 94565.44, 0.3620, 1600.37, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-08-01', 8, 100.742, 3316.45, 0.4454, 810.81, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-08-01', 8, 3.845, 36487.06, 0.3561, 1931.99, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-08-01', 8, 4.846, 40683.03, 0.2805, 1721.28, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-08-01', 8, 54.766, 6482.06, 0.2869, 1128.51, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-08-01', 8, 26.285, 14737.96, 0.4398, 1930.63, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-09-01', 9, 9.370, 60083.16, 0.2158, 2311.02, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-09-01', 9, 5.482, 67384.11, 0.2017, 1629.26, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-09-01', 9, 43.414, 12527.13, 0.4233, 2004.67, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-09-01', 9, 57.706, 9042.11, 0.4254, 1792.09, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-09-01', 9, 151.816, 755.91, 0.1924, 178.61, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-09-01', 9, 36.558, 25027.85, 0.2304, 2469.12, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-09-01', 9, 405.096, 1309.56, 0.2634, 529.21, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-09-01', 9, 146.758, 6024.98, 0.3451, 1718.65, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-09-01', 9, 114.373, 3790.63, 0.4070, 1525.40, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-09-01', 9, 22.670, 23041.78, 0.3456, 1733.40, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-09-01', 9, 4.087, 102232.80, 0.3798, 2426.31, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-09-01', 9, 160.095, 3318.38, 0.4503, 1158.82, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-09-01', 9, 6.856, 40305.73, 0.4076, 2195.59, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-09-01', 9, 6.467, 41684.53, 0.3117, 2459.66, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-09-01', 9, 54.519, 6959.29, 0.3131, 1909.62, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-09-01', 9, 21.729, 13918.97, 0.4029, 2453.88, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-09-01', 9, 3.363, 65547.63, 0.2464, 1908.40, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-09-01', 9, 7.787, 73693.16, 0.2625, 1718.87, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-09-01', 9, 29.021, 13493.31, 0.4303, 1942.18, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-09-01', 9, 34.512, 10172.98, 0.4949, 1183.39, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-09-01', 9, 252.201, 815.79, 0.2531, 296.71, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-09-01', 9, 17.065, 29443.35, 0.3435, 1979.08, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-09-01', 9, 241.734, 1285.52, 0.2798, 385.20, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-09-01', 9, 93.530, 5204.17, 0.2079, 1369.81, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-09-01', 9, 103.685, 3582.23, 0.3422, 1301.83, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-09-01', 9, 15.949, 22670.64, 0.3441, 2106.91, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-09-01', 9, 3.301, 84052.44, 0.2558, 1740.01, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-09-01', 9, 102.386, 3223.71, 0.4291, 885.07, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-09-01', 9, 6.830, 36153.49, 0.3273, 2230.14, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-09-01', 9, 4.158, 39617.79, 0.2541, 1954.43, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-09-01', 9, 62.753, 6326.74, 0.2702, 1212.74, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-09-01', 9, 33.680, 13058.17, 0.3673, 2047.34, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 1, '2026-10-01', 10, 7.087, 60583.37, 0.1953, 2717.65, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 1, '2026-10-01', 10, 3.310, 87200.64, 0.3991, 1943.78, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 1, '2026-10-01', 10, 33.806, 12793.95, 0.4244, 2292.26, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 1, '2026-10-01', 10, 45.137, 9051.46, 0.4454, 1852.39, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 1, '2026-10-01', 10, 168.972, 890.56, 0.2826, 198.79, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 1, '2026-10-01', 10, 42.082, 29949.11, 0.3405, 2636.57, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 1, '2026-10-01', 10, 311.389, 1550.33, 0.3889, 401.11, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 1, '2026-10-01', 10, 78.246, 6236.31, 0.3583, 1724.89, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 1, '2026-10-01', 10, 210.131, 3546.40, 0.3382, 1538.02, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 1, '2026-10-01', 10, 17.083, 20248.64, 0.2897, 2106.74, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 1, '2026-10-01', 10, 3.025, 103785.23, 0.4007, 2840.22, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 1, '2026-10-01', 10, 162.234, 3768.03, 0.5365, 1123.73, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 1, '2026-10-01', 10, 6.061, 39317.07, 0.4122, 2537.74, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 1, '2026-10-01', 10, 4.288, 49767.84, 0.4148, 2577.20, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 1, '2026-10-01', 10, 76.119, 7085.96, 0.3172, 2080.10, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 1, '2026-10-01', 10, 28.468, 14923.27, 0.4633, 2849.15, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (1, 2, '2026-10-01', 10, 6.279, 74475.97, 0.3617, 2016.04, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (2, 2, '2026-10-01', 10, 5.461, 73787.95, 0.2873, 1813.08, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (3, 2, '2026-10-01', 10, 28.041, 14283.54, 0.4690, 2086.16, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (4, 2, '2026-10-01', 10, 41.332, 8965.07, 0.4150, 1477.88, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (5, 2, '2026-10-01', 10, 145.780, 880.68, 0.3017, 171.51, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (6, 2, '2026-10-01', 10, 18.868, 25380.67, 0.2237, 2049.02, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (7, 2, '2026-10-01', 10, 153.079, 1420.64, 0.3414, 484.47, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (8, 2, '2026-10-01', 10, 88.075, 5397.39, 0.2331, 1529.28, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (9, 2, '2026-10-01', 10, 118.916, 3126.26, 0.2478, 1319.14, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (10, 2, '2026-10-01', 10, 15.238, 23287.23, 0.3532, 2186.96, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (11, 2, '2026-10-01', 10, 2.901, 81550.22, 0.2517, 1854.71, 15.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (12, 2, '2026-10-01', 10, 77.129, 4021.53, 0.5412, 1000.68, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (13, 2, '2026-10-01', 10, 4.923, 38375.24, 0.3732, 2386.31, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (14, 2, '2026-10-01', 10, 4.829, 39969.02, 0.2821, 2151.28, 40.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (15, 2, '2026-10-01', 10, 40.443, 7704.61, 0.3636, 1452.99, 25.00);
INSERT INTO historico_demanda_mensual (id_producto, id_local, mes, num_mes, y_unidades_vendidas, x_precio_unitario_base, x_margen_relativo, x_stock_inicio_mes, x_stock_minimo) VALUES (16, 2, '2026-10-01', 10, 23.994, 12527.24, 0.3318, 2098.66, 40.00);

-- ============================================================================
-- 7. Ventas, detalles, gastos operativos y cierres de caja
-- ============================================================================
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (1, '2026-01-03 09:15:00', 1, 1, 2, 'Efectivo', 1013538.64);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (1, 1, 5.31, 73817.59, 46844.64);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (1, 14, 335.75, 1270.99, 926.93);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (1, 23, 5.31, 36691.59, 23269.81);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (2, '2026-01-07 10:15:00', 1, 2, 2, 'Tarjeta', 601102.21);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (2, 4, 3.09, 66083.18, 55939.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (2, 16, 37.18, 6481.87, 4053.11);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (2, 24, 3.55, 43918.10, 29051.82);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (3, '2026-01-11 11:15:00', 1, 3, 2, 'Transferencia', 609926.60);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (3, 7, 21.69, 11767.30, 7258.07);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (3, 18, 73.99, 3212.20, 2355.51);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (3, 25, 18.42, 6353.05, 4619.94);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (4, '2026-01-15 12:15:00', 1, 4, 2, 'Crédito', 902356.35);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (4, 8, 47.49, 7742.85, 5370.44);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (4, 20, 11.18, 23511.45, 14814.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (4, 27, 21.77, 12484.63, 8141.23);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (5, '2026-01-19 13:15:00', 1, 1, 2, 'Efectivo', 382283.14);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (5, 9, 264.35, 830.29, 620.97);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (5, 21, 2.00, 81397.99, 63799.74);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (6, '2026-01-23 14:15:00', 1, 2, 2, 'Tarjeta', 731030.60);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (6, 11, 12.45, 32257.72, 19599.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (6, 22, 99.33, 3316.44, 1833.00);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-01-05', 1, 'Arriendo local', 650000.00),
    ('2026-01-15', 1, 'Servicios públicos e internet', 147379.94),
    ('2026-01-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (7, '2026-01-03 09:15:00', 2, 1, 3, 'Efectivo', 577541.50);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (7, 1, 3.17, 59370.39, 47193.52);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (7, 14, 195.33, 1342.03, 949.75);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (7, 23, 3.81, 33385.47, 24368.05);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (8, '2026-01-07 10:15:00', 2, 2, 3, 'Tarjeta', 507422.76);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (8, 4, 3.55, 68853.80, 55695.84);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (8, 16, 35.66, 5106.12, 4027.20);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (8, 24, 2.08, 38897.85, 29986.35);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (9, '2026-01-11 11:15:00', 2, 3, 3, 'Transferencia', 649543.11);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (9, 7, 14.44, 13985.34, 7391.25);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (9, 18, 79.50, 3216.49, 2298.18);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (9, 25, 25.43, 7545.57, 4921.98);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (10, '2026-01-15 12:15:00', 2, 4, 3, 'Crédito', 579607.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (10, 8, 18.50, 9973.97, 4994.96);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (10, 20, 9.89, 21127.37, 14653.94);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (10, 27, 12.32, 15108.72, 8462.39);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (11, '2026-01-19 13:15:00', 2, 1, 3, 'Efectivo', 279188.73);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (11, 9, 164.05, 806.64, 601.19);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (11, 21, 1.82, 80692.00, 63665.99);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (12, '2026-01-23 14:15:00', 2, 2, 3, 'Tarjeta', 461975.81);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (12, 11, 8.47, 30235.81, 18791.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (12, 22, 68.80, 2992.42, 1801.74);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-01-05', 2, 'Arriendo local', 450000.00),
    ('2026-01-15', 2, 'Servicios públicos e internet', 125875.38),
    ('2026-01-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (13, '2026-02-03 09:15:00', 1, 1, 2, 'Efectivo', 979656.71);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (13, 1, 5.46, 64923.88, 48868.20);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (13, 14, 239.91, 1620.54, 960.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (13, 23, 5.57, 42439.60, 23307.83);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (14, '2026-02-07 10:15:00', 1, 2, 2, 'Tarjeta', 926218.57);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (14, 4, 3.31, 85087.04, 54455.71);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (14, 16, 89.51, 5360.58, 4173.21);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (14, 24, 3.53, 46672.79, 28675.76);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (15, '2026-02-11 11:15:00', 1, 3, 2, 'Transferencia', 1070826.52);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (15, 7, 51.54, 10643.98, 7296.45);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (15, 18, 70.19, 3757.11, 2240.74);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (15, 25, 32.85, 7869.84, 4940.69);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (16, '2026-02-15 12:15:00', 1, 4, 2, 'Crédito', 940090.43);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (16, 8, 31.48, 9572.88, 5090.86);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (16, 20, 12.75, 25079.92, 15037.92);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (16, 27, 22.61, 14107.35, 8331.80);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (17, '2026-02-19 13:15:00', 1, 1, 2, 'Efectivo', 478287.92);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (17, 9, 326.95, 919.50, 637.31);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (17, 21, 2.00, 88828.70, 63743.48);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (18, '2026-02-23 14:15:00', 1, 2, 2, 'Tarjeta', 1020321.55);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (18, 11, 26.66, 26492.48, 18610.97);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (18, 22, 84.74, 3705.83, 1809.93);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-02-05', 1, 'Arriendo local', 650000.00),
    ('2026-02-15', 1, 'Servicios públicos e internet', 134626.03),
    ('2026-02-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (19, '2026-02-03 09:15:00', 2, 1, 3, 'Efectivo', 628224.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (19, 1, 3.69, 64695.10, 47525.02);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (19, 14, 158.44, 1651.25, 975.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (19, 23, 3.34, 38285.94, 24257.97);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (20, '2026-02-07 10:15:00', 2, 2, 3, 'Tarjeta', 640985.48);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (20, 4, 2.53, 71133.14, 54395.51);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (20, 16, 66.62, 5457.93, 4116.37);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (20, 24, 2.00, 48705.67, 29369.52);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (21, '2026-02-11 11:15:00', 2, 3, 3, 'Transferencia', 863251.19);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (21, 7, 32.60, 11975.71, 7276.44);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (21, 18, 84.54, 3362.33, 2383.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (21, 25, 25.12, 7507.63, 4617.94);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (22, '2026-02-15 12:15:00', 2, 4, 3, 'Crédito', 721464.50);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (22, 8, 32.99, 7880.44, 5013.54);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (22, 20, 15.05, 20335.02, 14332.12);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (22, 27, 11.04, 14080.32, 8172.22);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (23, '2026-02-19 13:15:00', 2, 1, 3, 'Efectivo', 361374.24);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (23, 9, 216.71, 916.28, 631.23);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (23, 21, 2.00, 81403.60, 59750.24);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (24, '2026-02-23 14:15:00', 2, 2, 3, 'Tarjeta', 801174.08);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (24, 11, 15.07, 26540.62, 18907.54);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (24, 22, 115.55, 3472.15, 1753.09);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-02-05', 2, 'Arriendo local', 450000.00),
    ('2026-02-15', 2, 'Servicios públicos e internet', 132812.38),
    ('2026-02-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (25, '2026-03-03 09:15:00', 1, 1, 2, 'Efectivo', 766606.60);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (25, 1, 5.28, 65676.49, 49769.64);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (25, 14, 145.64, 1625.11, 950.36);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (25, 23, 4.59, 39902.77, 24228.96);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (26, '2026-03-07 10:15:00', 1, 2, 2, 'Tarjeta', 1010716.40);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (26, 4, 5.07, 65130.60, 55361.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (26, 16, 95.13, 5034.18, 4232.74);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (26, 24, 5.24, 38473.80, 28035.86);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (27, '2026-03-11 11:15:00', 1, 3, 2, 'Transferencia', 1186585.21);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (27, 7, 30.04, 13237.76, 7577.29);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (27, 18, 130.46, 4086.07, 2383.00);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (27, 25, 36.97, 6920.59, 4919.85);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (28, '2026-03-15 12:15:00', 1, 4, 2, 'Crédito', 1154761.27);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (28, 8, 43.89, 8129.09, 5304.23);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (28, 20, 18.78, 20869.19, 14700.26);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (28, 27, 29.56, 13736.54, 8149.89);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (29, '2026-03-19 13:15:00', 1, 1, 2, 'Efectivo', 545749.61);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (29, 9, 403.49, 856.93, 613.65);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (29, 21, 2.00, 99993.46, 59976.08);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (30, '2026-03-23 14:15:00', 1, 2, 2, 'Tarjeta', 1090303.27);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (30, 11, 25.37, 27892.90, 19379.99);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (30, 22, 97.94, 3907.09, 1778.51);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-03-05', 1, 'Arriendo local', 650000.00),
    ('2026-03-15', 1, 'Servicios públicos e internet', 150776.49),
    ('2026-03-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (31, '2026-03-03 09:15:00', 2, 1, 3, 'Efectivo', 744198.73);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (31, 1, 3.40, 67849.55, 46124.12);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (31, 14, 207.03, 1624.50, 915.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (31, 23, 5.35, 33119.63, 24180.64);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (32, '2026-03-07 10:15:00', 2, 2, 3, 'Tarjeta', 713757.73);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (32, 4, 3.01, 79401.99, 55065.28);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (32, 16, 64.16, 5347.97, 4087.99);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (32, 24, 3.02, 43586.75, 28802.12);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (33, '2026-03-11 11:15:00', 2, 3, 3, 'Transferencia', 745021.31);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (33, 7, 24.73, 12030.76, 7371.25);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (33, 18, 63.22, 3143.95, 2387.20);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (33, 25, 31.14, 7987.80, 4920.48);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (34, '2026-03-15 12:15:00', 2, 4, 3, 'Crédito', 759419.55);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (34, 8, 27.00, 10268.67, 5010.08);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (34, 20, 13.62, 19773.27, 14976.27);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (34, 27, 17.06, 12476.76, 8167.29);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (35, '2026-03-19 13:15:00', 2, 1, 3, 'Efectivo', 419912.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (35, 9, 221.21, 1010.14, 598.81);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (35, 21, 2.00, 98229.86, 62562.60);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (36, '2026-03-23 14:15:00', 2, 2, 3, 'Tarjeta', 669950.06);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (36, 11, 13.64, 30173.65, 18930.95);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (36, 22, 86.05, 3002.69, 1782.10);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-03-05', 2, 'Arriendo local', 450000.00),
    ('2026-03-15', 2, 'Servicios públicos e internet', 148684.48),
    ('2026-03-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (37, '2026-04-03 09:15:00', 1, 1, 2, 'Efectivo', 1121095.09);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (37, 1, 7.88, 70165.96, 46955.06);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (37, 14, 212.25, 1503.11, 977.47);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (37, 23, 6.37, 39113.38, 23116.01);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (38, '2026-04-07 10:15:00', 1, 2, 2, 'Tarjeta', 1210010.58);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (38, 4, 5.71, 79911.87, 54084.35);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (38, 16, 71.58, 6749.66, 4097.72);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (38, 24, 5.46, 49555.52, 27984.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (39, '2026-04-11 11:15:00', 1, 3, 2, 'Transferencia', 1120963.89);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (39, 7, 36.49, 13820.68, 7530.89);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (39, 18, 95.95, 3319.36, 2221.98);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (39, 25, 38.54, 7736.24, 4678.88);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (40, '2026-04-15 12:15:00', 1, 4, 2, 'Crédito', 993993.28);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (40, 8, 44.97, 7727.71, 5305.85);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (40, 20, 18.12, 21828.15, 14694.71);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (40, 27, 19.35, 12969.10, 8175.72);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (41, '2026-04-19 13:15:00', 1, 1, 2, 'Efectivo', 450228.07);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (41, 9, 335.92, 804.22, 601.96);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (41, 21, 2.27, 79327.97, 60360.65);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (42, '2026-04-23 14:15:00', 1, 2, 2, 'Tarjeta', 1203479.45);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (42, 11, 31.30, 27202.58, 19020.04);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (42, 22, 101.78, 3458.82, 1757.77);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-04-05', 1, 'Arriendo local', 650000.00),
    ('2026-04-15', 1, 'Servicios públicos e internet', 156226.28),
    ('2026-04-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (43, '2026-04-03 09:15:00', 2, 1, 3, 'Efectivo', 813000.74);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (43, 1, 4.56, 62949.71, 48817.50);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (43, 14, 249.41, 1480.79, 939.12);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (43, 23, 4.33, 36172.34, 24014.82);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (44, '2026-04-07 10:15:00', 2, 2, 3, 'Tarjeta', 747549.04);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (44, 4, 4.25, 74801.00, 54140.96);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (44, 16, 55.96, 5285.56, 4016.50);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (44, 24, 2.97, 45072.34, 28197.26);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (45, '2026-04-11 11:15:00', 2, 3, 3, 'Transferencia', 640433.75);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (45, 7, 22.11, 12039.82, 7211.85);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (45, 18, 53.70, 3367.90, 2239.99);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (45, 25, 31.03, 6231.94, 4737.52);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (46, '2026-04-15 12:15:00', 2, 4, 3, 'Crédito', 791700.92);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (46, 8, 22.72, 10054.42, 5239.36);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (46, 20, 14.02, 21325.85, 15045.39);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (46, 27, 19.03, 13887.34, 8181.03);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (47, '2026-04-19 13:15:00', 2, 1, 3, 'Efectivo', 442772.00);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (47, 9, 282.23, 879.59, 599.53);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (47, 21, 2.28, 85318.12, 60371.10);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (48, '2026-04-23 14:15:00', 2, 2, 3, 'Tarjeta', 872202.99);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (48, 11, 22.28, 25315.81, 18670.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (48, 22, 94.27, 3268.98, 1838.80);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-04-05', 2, 'Arriendo local', 450000.00),
    ('2026-04-15', 2, 'Servicios públicos e internet', 128042.86),
    ('2026-04-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (49, '2026-05-03 09:15:00', 1, 1, 2, 'Efectivo', 988812.65);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (49, 1, 6.16, 76762.39, 49266.10);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (49, 14, 218.84, 1468.95, 980.82);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (49, 23, 5.19, 37474.24, 23522.58);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (50, '2026-05-07 10:15:00', 1, 2, 2, 'Tarjeta', 1039626.13);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (50, 4, 4.25, 81497.55, 54318.12);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (50, 16, 87.54, 5607.78, 3981.52);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (50, 24, 4.74, 42691.24, 28910.51);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (51, '2026-05-11 11:15:00', 1, 3, 2, 'Transferencia', 1123765.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (51, 7, 28.64, 13607.25, 7320.70);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (51, 18, 109.39, 3636.14, 2372.58);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (51, 25, 45.53, 7386.26, 4802.55);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (52, '2026-05-15 12:15:00', 1, 4, 2, 'Crédito', 1107472.05);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (52, 8, 38.10, 9062.28, 5141.03);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (52, 20, 17.05, 23610.05, 13958.26);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (52, 27, 26.13, 13763.79, 8328.47);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (53, '2026-05-19 13:15:00', 1, 1, 2, 'Efectivo', 539421.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (53, 9, 239.94, 963.58, 616.98);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (53, 21, 3.01, 102398.73, 61213.96);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (54, '2026-05-23 14:15:00', 1, 2, 2, 'Tarjeta', 775388.08);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (54, 11, 14.25, 28523.26, 18594.31);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (54, 22, 98.82, 3733.37, 1831.59);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-05-05', 1, 'Arriendo local', 650000.00),
    ('2026-05-15', 1, 'Servicios públicos e internet', 139767.26),
    ('2026-05-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (55, '2026-05-03 09:15:00', 2, 1, 3, 'Efectivo', 671295.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (55, 1, 3.95, 60911.80, 48290.88);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (55, 14, 201.27, 1449.29, 943.78);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (55, 23, 4.19, 33173.17, 23390.40);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (56, '2026-05-07 10:15:00', 2, 2, 3, 'Tarjeta', 950948.05);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (56, 4, 5.06, 85702.96, 53787.18);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (56, 16, 76.31, 5038.18, 4153.48);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (56, 24, 3.52, 37735.10, 28203.21);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (57, '2026-05-11 11:15:00', 2, 3, 3, 'Transferencia', 1558449.65);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (57, 7, 46.07, 13770.87, 7275.15);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (57, 18, 200.20, 3220.56, 2284.34);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (57, 25, 45.20, 6178.53, 4693.21);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (58, '2026-05-15 12:15:00', 2, 4, 3, 'Crédito', 778323.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (58, 8, 34.05, 8555.03, 5326.36);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (58, 20, 14.47, 20085.38, 14961.60);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (58, 27, 16.10, 12198.11, 8299.59);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (59, '2026-05-19 13:15:00', 2, 1, 3, 'Efectivo', 338286.96);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (59, 9, 202.13, 889.87, 640.80);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (59, 21, 2.00, 79208.77, 61862.05);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (60, '2026-05-23 14:15:00', 2, 2, 3, 'Tarjeta', 677106.38);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (60, 11, 13.74, 26145.37, 18926.63);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (60, 22, 90.16, 3525.61, 1791.36);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-05-05', 2, 'Arriendo local', 450000.00),
    ('2026-05-15', 2, 'Servicios públicos e internet', 126042.90),
    ('2026-05-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (61, '2026-06-03 09:15:00', 1, 1, 2, 'Efectivo', 1173792.61);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (61, 1, 8.10, 62760.71, 48852.94);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (61, 14, 289.57, 1444.53, 979.97);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (61, 23, 7.73, 31971.32, 23358.25);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (62, '2026-06-07 10:15:00', 1, 2, 2, 'Tarjeta', 1305386.30);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (62, 4, 5.89, 69273.64, 53105.17);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (62, 16, 106.24, 6136.26, 4020.48);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (62, 24, 5.77, 42538.70, 28509.44);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (63, '2026-06-11 11:15:00', 1, 3, 2, 'Transferencia', 1295039.90);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (63, 7, 27.95, 10945.66, 7324.84);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (63, 18, 91.41, 4123.15, 2304.84);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (63, 25, 90.54, 6761.78, 4825.21);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (64, '2026-06-15 12:15:00', 1, 4, 2, 'Crédito', 1294477.57);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (64, 8, 71.53, 8572.91, 5100.02);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (64, 20, 14.33, 22505.01, 14238.92);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (64, 27, 29.06, 12345.51, 7892.48);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (65, '2026-06-19 13:15:00', 1, 1, 2, 'Efectivo', 587103.55);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (65, 9, 279.94, 818.77, 626.20);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (65, 21, 3.54, 101100.87, 60539.20);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (66, '2026-06-23 14:15:00', 1, 2, 2, 'Tarjeta', 1003908.35);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (66, 11, 12.98, 32334.28, 19400.57);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (66, 22, 148.46, 3935.13, 1788.12);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-06-05', 1, 'Arriendo local', 650000.00),
    ('2026-06-15', 1, 'Servicios públicos e internet', 132652.33),
    ('2026-06-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (67, '2026-06-03 09:15:00', 2, 1, 3, 'Efectivo', 654269.29);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (67, 1, 4.12, 58849.09, 47985.55);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (67, 14, 152.57, 1601.90, 931.02);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (67, 23, 4.79, 34949.72, 24076.86);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (68, '2026-06-07 10:15:00', 2, 2, 3, 'Tarjeta', 936969.36);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (68, 4, 5.76, 66313.14, 54986.86);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (68, 16, 72.17, 5084.79, 4167.49);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (68, 24, 4.13, 45529.39, 28378.47);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (69, '2026-06-11 11:15:00', 2, 3, 3, 'Transferencia', 1039609.20);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (69, 7, 35.47, 12255.60, 7347.23);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (69, 18, 104.45, 3673.38, 2376.31);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (69, 25, 27.62, 8009.36, 4811.22);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (70, '2026-06-15 12:15:00', 2, 4, 3, 'Crédito', 979803.67);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (70, 8, 35.49, 9243.62, 5142.23);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (70, 20, 13.57, 21829.81, 14920.68);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (70, 27, 23.68, 15013.39, 8517.10);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (71, '2026-06-19 13:15:00', 2, 1, 3, 'Efectivo', 444543.31);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (71, 9, 309.12, 784.12, 642.35);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (71, 21, 2.00, 101078.07, 59706.82);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (72, '2026-06-23 14:15:00', 2, 2, 3, 'Tarjeta', 829650.09);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (72, 11, 15.86, 30485.52, 19465.00);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (72, 22, 93.40, 3706.10, 1777.07);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-06-05', 2, 'Arriendo local', 450000.00),
    ('2026-06-15', 2, 'Servicios públicos e internet', 142687.44),
    ('2026-06-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (73, '2026-07-03 09:15:00', 1, 1, 2, 'Efectivo', 1052342.53);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (73, 1, 6.88, 66395.68, 48913.70);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (73, 14, 339.25, 1384.80, 916.46);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (73, 23, 3.71, 33894.03, 24352.86);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (74, '2026-07-07 10:15:00', 1, 2, 2, 'Tarjeta', 974466.57);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (74, 4, 5.04, 71355.83, 52846.13);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (74, 16, 77.13, 5287.40, 4203.48);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (74, 24, 4.93, 41991.08, 29414.75);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (75, '2026-07-11 11:15:00', 1, 3, 2, 'Transferencia', 1270770.23);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (75, 7, 31.11, 12229.15, 7430.43);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (75, 18, 114.24, 3639.93, 2317.18);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (75, 25, 59.18, 8017.84, 4914.13);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (76, '2026-07-15 12:15:00', 1, 4, 2, 'Crédito', 1377629.58);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (76, 8, 66.66, 7891.41, 5165.72);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (76, 20, 21.58, 19554.80, 14951.60);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (76, 27, 28.90, 14864.90, 8328.80);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (77, '2026-07-19 13:15:00', 1, 1, 2, 'Efectivo', 558553.72);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (77, 9, 383.69, 871.39, 625.66);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (77, 21, 2.23, 100542.64, 62768.77);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (78, '2026-07-23 14:15:00', 1, 2, 2, 'Tarjeta', 1479007.15);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (78, 11, 40.06, 25734.31, 18575.02);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (78, 22, 137.97, 3247.74, 1832.05);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-07-05', 1, 'Arriendo local', 650000.00),
    ('2026-07-15', 1, 'Servicios públicos e internet', 125928.76),
    ('2026-07-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (79, '2026-07-03 09:15:00', 2, 1, 3, 'Efectivo', 774708.89);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (79, 1, 4.59, 73155.42, 46687.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (79, 14, 151.38, 1540.55, 917.09);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (79, 23, 6.21, 33126.74, 23871.13);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (80, '2026-07-07 10:15:00', 2, 2, 3, 'Tarjeta', 906871.83);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (80, 4, 3.07, 83249.65, 55435.94);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (80, 16, 67.98, 6557.62, 4255.24);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (80, 24, 5.01, 41019.64, 30124.82);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (81, '2026-07-11 11:15:00', 2, 3, 3, 'Transferencia', 1060506.30);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (81, 7, 34.04, 11701.39, 7569.63);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (81, 18, 116.02, 3200.49, 2347.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (81, 25, 43.96, 6616.70, 4689.92);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (82, '2026-07-15 12:15:00', 2, 4, 3, 'Crédito', 802903.32);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (82, 8, 35.43, 9107.96, 5316.32);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (82, 20, 9.72, 21642.96, 14236.74);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (82, 27, 20.15, 13391.50, 8507.62);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (83, '2026-07-19 13:15:00', 2, 1, 3, 'Efectivo', 486494.12);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (83, 9, 288.62, 890.89, 642.96);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (83, 21, 2.53, 90658.28, 60333.09);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (84, '2026-07-23 14:15:00', 2, 2, 3, 'Tarjeta', 762505.83);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (84, 11, 11.64, 32238.30, 19284.95);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (84, 22, 104.96, 3689.52, 1822.25);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-07-05', 2, 'Arriendo local', 450000.00),
    ('2026-07-15', 2, 'Servicios públicos e internet', 131959.32),
    ('2026-07-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (85, '2026-08-03 09:15:00', 1, 1, 2, 'Efectivo', 1369663.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (85, 1, 7.92, 73642.58, 49038.59);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (85, 14, 304.59, 1606.65, 971.22);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (85, 23, 7.93, 37458.39, 24400.40);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (86, '2026-08-07 10:15:00', 1, 2, 2, 'Tarjeta', 1236564.86);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (86, 4, 7.38, 65341.60, 55814.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (86, 16, 68.05, 6761.39, 3982.46);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (86, 24, 6.11, 48155.69, 28026.61);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (87, '2026-08-11 11:15:00', 1, 3, 2, 'Transferencia', 1433500.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (87, 7, 44.87, 12430.71, 7270.72);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (87, 18, 112.97, 3818.66, 2311.05);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (87, 25, 56.35, 7885.36, 4781.68);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (88, '2026-08-15 12:15:00', 1, 4, 2, 'Crédito', 1468360.07);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (88, 8, 42.78, 8977.31, 5018.32);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (88, 20, 21.82, 19218.62, 14381.29);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (88, 27, 56.74, 11719.43, 8033.67);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (89, '2026-08-19 13:15:00', 1, 1, 2, 'Efectivo', 459982.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (89, 9, 213.10, 958.56, 610.60);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (89, 21, 2.63, 97229.23, 63490.69);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (90, '2026-08-23 14:15:00', 1, 2, 2, 'Tarjeta', 1143676.65);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (90, 11, 25.79, 28328.48, 19152.89);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (90, 22, 111.14, 3716.80, 1732.40);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-08-05', 1, 'Arriendo local', 650000.00),
    ('2026-08-15', 1, 'Servicios públicos e internet', 147745.96),
    ('2026-08-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (91, '2026-08-03 09:15:00', 2, 1, 3, 'Efectivo', 713750.78);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (91, 1, 5.12, 62271.97, 49830.03);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (91, 14, 164.37, 1547.99, 948.92);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (91, 23, 3.85, 36487.06, 23494.02);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (92, '2026-08-07 10:15:00', 2, 2, 3, 'Tarjeta', 850116.20);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (92, 4, 3.89, 75958.86, 54242.22);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (92, 16, 66.32, 5387.87, 4140.58);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (92, 24, 4.85, 40683.03, 29271.44);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (93, '2026-08-11 11:15:00', 2, 3, 3, 'Transferencia', 1095614.37);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (93, 7, 21.35, 14361.25, 7785.23);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (93, 18, 135.53, 3202.09, 2339.77);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (93, 25, 54.77, 6482.06, 4622.36);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (94, '2026-08-15 12:15:00', 2, 4, 3, 'Crédito', 1073978.94);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (94, 8, 48.44, 7732.76, 5098.98);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (94, 20, 12.76, 24446.95, 14435.92);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (94, 27, 26.29, 14737.96, 8256.21);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (95, '2026-08-19 13:15:00', 2, 1, 3, 'Efectivo', 485642.26);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (95, 9, 279.23, 939.97, 632.04);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (95, 21, 2.36, 94565.44, 60332.75);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (96, '2026-08-23 14:15:00', 2, 2, 3, 'Tarjeta', 806294.79);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (96, 11, 19.22, 24567.93, 19558.53);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (96, 22, 100.74, 3316.45, 1839.30);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-08-05', 2, 'Arriendo local', 450000.00),
    ('2026-08-15', 2, 'Servicios públicos e internet', 144072.95),
    ('2026-08-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (97, '2026-09-03 09:15:00', 1, 1, 2, 'Efectivo', 1369979.27);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (97, 1, 9.37, 60083.16, 47117.21);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (97, 14, 405.10, 1309.56, 964.62);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (97, 23, 6.86, 40305.73, 23877.11);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (98, '2026-09-07 10:15:00', 1, 2, 2, 'Tarjeta', 1523189.90);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (98, 4, 5.48, 67384.11, 53792.74);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (98, 16, 146.76, 6024.98, 3945.76);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (98, 24, 6.47, 41684.53, 28691.46);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (99, '2026-09-11 11:15:00', 1, 3, 2, 'Transferencia', 1356757.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (99, 7, 43.41, 12527.13, 7224.40);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (99, 18, 114.37, 3790.63, 2247.84);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (99, 25, 54.52, 6959.29, 4780.34);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (100, '2026-09-15 12:15:00', 1, 4, 2, 'Crédito', 1346636.54);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (100, 8, 57.71, 9042.11, 5195.60);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (100, 20, 22.67, 23041.78, 15078.54);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (100, 27, 21.73, 13918.97, 8311.02);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (101, '2026-09-19 13:15:00', 1, 1, 2, 'Efectivo', 532894.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (101, 9, 151.82, 755.91, 610.47);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (101, 21, 4.09, 102232.80, 63404.78);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (102, '2026-09-23 14:15:00', 1, 2, 2, 'Tarjeta', 1446257.65);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (102, 11, 36.56, 25027.85, 19261.43);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (102, 22, 160.09, 3318.38, 1824.11);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-09-05', 1, 'Arriendo local', 650000.00),
    ('2026-09-15', 1, 'Servicios públicos e internet', 132715.42),
    ('2026-09-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (103, '2026-09-03 09:15:00', 2, 1, 3, 'Efectivo', 777917.12);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (103, 1, 3.36, 65547.63, 49396.69);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (103, 14, 241.73, 1285.52, 925.83);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (103, 23, 6.83, 36153.49, 24320.45);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (104, '2026-09-07 10:15:00', 2, 2, 3, 'Tarjeta', 1225625.74);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (104, 4, 7.79, 73693.16, 54348.71);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (104, 16, 93.53, 5204.17, 4122.22);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (104, 24, 4.16, 39617.79, 29550.91);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (105, '2026-09-11 11:15:00', 2, 3, 3, 'Transferencia', 1160020.22);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (105, 7, 29.02, 13493.31, 7687.14);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (105, 18, 103.69, 3582.23, 2356.39);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (105, 25, 62.75, 6326.74, 4617.25);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (106, '2026-09-15 12:15:00', 2, 4, 3, 'Crédito', 1152465.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (106, 8, 34.51, 10172.98, 5138.37);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (106, 20, 15.95, 22670.64, 14869.67);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (106, 27, 33.68, 13058.17, 8261.90);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (107, '2026-09-19 13:15:00', 2, 1, 3, 'Efectivo', 483115.29);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (107, 9, 252.20, 815.79, 609.31);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (107, 21, 3.30, 84052.44, 62551.83);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (108, '2026-09-23 14:15:00', 2, 2, 3, 'Tarjeta', 832673.65);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (108, 11, 17.07, 29443.35, 19329.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (108, 22, 102.39, 3223.71, 1840.42);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-09-05', 2, 'Arriendo local', 450000.00),
    ('2026-09-15', 2, 'Servicios públicos e internet', 145624.30),
    ('2026-09-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (109, '2026-10-03 09:15:00', 1, 1, 2, 'Efectivo', 1150554.80);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (109, 1, 7.09, 60583.37, 48751.44);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (109, 14, 311.39, 1550.33, 947.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (109, 23, 6.06, 39317.07, 23110.57);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (110, '2026-10-07 10:15:00', 1, 2, 2, 'Tarjeta', 990129.41);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (110, 4, 3.31, 87200.64, 52398.86);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (110, 16, 78.25, 6236.31, 4001.84);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (110, 24, 4.29, 49767.84, 29124.14);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (111, '2026-10-11 11:15:00', 1, 3, 2, 'Transferencia', 1717151.76);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (111, 7, 33.81, 12793.95, 7364.20);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (111, 18, 210.13, 3546.40, 2347.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (111, 25, 76.12, 7085.96, 4838.29);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (112, '2026-10-15 12:15:00', 1, 4, 2, 'Crédito', 1179295.17);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (112, 8, 45.14, 9051.46, 5019.94);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (112, 20, 17.08, 20248.64, 14382.61);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (112, 27, 28.47, 14923.27, 8009.32);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (113, '2026-10-19 13:15:00', 1, 1, 2, 'Efectivo', 463909.32);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (113, 9, 168.97, 890.56, 638.89);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (113, 21, 3.02, 103785.23, 62198.49);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (114, '2026-10-23 14:15:00', 1, 2, 2, 'Tarjeta', 1871546.06);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (114, 11, 42.08, 29949.11, 19751.44);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (114, 22, 162.23, 3768.03, 1746.48);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-10-05', 1, 'Arriendo local', 650000.00),
    ('2026-10-15', 1, 'Servicios públicos e internet', 153330.07),
    ('2026-10-28', 1, 'Nómina y prestaciones', 750000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (115, '2026-10-03 09:15:00', 2, 1, 3, 'Efectivo', 873986.84);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (115, 1, 6.28, 74475.97, 47538.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (115, 14, 153.08, 1420.64, 935.63);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (115, 23, 4.92, 38375.24, 24053.60);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (116, '2026-10-07 10:15:00', 2, 2, 3, 'Tarjeta', 1071334.68);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (116, 4, 5.46, 73787.95, 52588.67);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (116, 16, 88.08, 5397.39, 4139.26);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (116, 24, 4.83, 39969.02, 28693.76);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (117, '2026-10-11 11:15:00', 2, 3, 3, 'Transferencia', 1083859.73);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (117, 7, 28.04, 14283.54, 7584.56);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (117, 18, 118.92, 3126.26, 2351.57);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (117, 25, 40.44, 7704.61, 4903.21);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (118, '2026-10-15 12:15:00', 2, 4, 3, 'Crédito', 1025952.22);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (118, 8, 41.33, 8965.07, 5244.57);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (118, 20, 15.24, 23287.23, 15062.18);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (118, 27, 23.99, 12527.24, 8370.70);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (119, '2026-10-19 13:15:00', 2, 1, 3, 'Efectivo', 364881.17);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (119, 9, 145.78, 880.68, 614.98);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (119, 21, 2.90, 81550.22, 61024.03);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES (120, '2026-10-23 14:15:00', 2, 2, 3, 'Tarjeta', 789113.85);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (120, 11, 18.87, 25380.67, 19703.01);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES (120, 22, 77.13, 4021.53, 1845.08);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-10-05', 2, 'Arriendo local', 450000.00),
    ('2026-10-15', 2, 'Servicios públicos e internet', 125227.46),
    ('2026-10-28', 2, 'Nómina y prestaciones', 550000.00);
INSERT INTO venta (id_venta, fecha, id_local, id_cliente, id_trabajador, metodo_pago, total) VALUES
    (121, '2026-11-12 10:30:00', 1, 2, 2, 'Efectivo', 745000.00),
    (122, '2026-11-24 16:45:00', 2, 3, 3, 'Transferencia', 1280000.00),
    (123, '2026-11-27 14:20:00', 1, 4, 2, 'Tarjeta', 3450000.00);
INSERT INTO detalle_venta (id_venta, id_presentacion, cantidad, precio_unitario, costo_unitario) VALUES
    (121, 1, 10.00, 74500.00, 48425.00),
    (122, 9, 1500.00, 853.33, 640.00),
    (123, 21, 40.00, 86250.00, 56000.00);
INSERT INTO gasto_operativo (fecha, id_local, concepto, monto) VALUES
    ('2026-11-05', 1, 'Arriendo local', 650000.00),
    ('2026-11-05', 2, 'Arriendo local', 450000.00);
SELECT setval(pg_get_serial_sequence('venta', 'id_venta'), 123);

INSERT INTO cierre_caja (fecha, id_local, id_trabajador, efectivo_contado, total_sistema, diferencia, observacion) VALUES
    ('2026-11-12', 1, 2, 745000.00, 745000.00, 0.00, 'Cierre cuadrado sin novedad'),
    ('2026-10-30', 2, 3, 985000.00, 990000.00, -5000.00, 'Faltante menor en sencillo');

-- ============================================================================
-- 8. Vistas y función cerrar_dia() usadas por Streamlit
-- ============================================================================

CREATE OR REPLACE VIEW v_stock AS
SELECT
    l.id_local,
    l.nombre AS local,
    p.sku,
    p.nombre AS producto,
    p.categoria,
    p.unidad_base,
    i.stock_actual,
    i.stock_minimo,
    p.precio_unitario_base,
    CASE
        WHEN i.stock_actual < i.stock_minimo THEN 'Por agotarse'
        WHEN i.stock_actual < i.stock_minimo * 1.5 THEN 'Stock medio'
        ELSE 'Disponible'
    END AS estado
FROM inventario i
JOIN local l ON l.id_local = i.id_local
JOIN producto p ON p.id_producto = i.id_producto
ORDER BY l.id_local, p.categoria, p.sku;

CREATE OR REPLACE VIEW v_por_agotarse AS
SELECT
    l.id_local,
    l.nombre AS local,
    p.sku,
    p.nombre AS producto,
    p.categoria,
    i.stock_actual,
    i.stock_minimo,
    (i.stock_minimo - i.stock_actual) AS faltante_minimo,
    GREATEST(i.stock_minimo * 2 - i.stock_actual, 0) AS reposicion_sugerida
FROM inventario i
JOIN local l ON l.id_local = i.id_local
JOIN producto p ON p.id_producto = i.id_producto
WHERE i.stock_actual < i.stock_minimo
ORDER BY faltante_minimo DESC, l.id_local, p.sku;

CREATE OR REPLACE VIEW v_balance_mensual AS
WITH ventas_mes AS (
    SELECT
        date_trunc('month', v.fecha)::date AS mes_fecha,
        COUNT(DISTINCT v.id_venta) AS num_ventas,
        ROUND(SUM(dv.cantidad * dv.precio_unitario), 2) AS ingresos_ventas,
        ROUND(SUM(dv.cantidad * dv.costo_unitario), 2) AS costo_mercancia
    FROM venta v
    JOIN detalle_venta dv ON dv.id_venta = v.id_venta
    GROUP BY date_trunc('month', v.fecha)::date
),
gastos_mes AS (
    SELECT
        date_trunc('month', fecha)::date AS mes_fecha,
        ROUND(SUM(monto), 2) AS gastos_operativos
    FROM gasto_operativo
    GROUP BY date_trunc('month', fecha)::date
)
SELECT
    to_char(vm.mes_fecha, 'YYYY-MM') AS mes,
    vm.num_ventas,
    vm.ingresos_ventas,
    vm.costo_mercancia,
    (vm.ingresos_ventas - vm.costo_mercancia) AS utilidad_bruta,
    COALESCE(gm.gastos_operativos, 0.00) AS gastos_operativos,
    (vm.ingresos_ventas - vm.costo_mercancia - COALESCE(gm.gastos_operativos, 0.00)) AS utilidad_neta,
    ROUND(((vm.ingresos_ventas - vm.costo_mercancia) / NULLIF(vm.ingresos_ventas, 0)) * 100.0, 2) AS margen_bruto_pct
FROM ventas_mes vm
LEFT JOIN gastos_mes gm ON gm.mes_fecha = vm.mes_fecha
ORDER BY vm.mes_fecha;

CREATE OR REPLACE VIEW v_datos_modelo_a AS
SELECT
    p.sku,
    p.nombre AS nombre_producto,
    p.categoria AS categoria_producto,
    h.id_local,
    l.nombre AS nombre_local,
    to_char(h.mes, 'YYYY-MM-DD') AS mes,
    h.num_mes,
    h.y_unidades_vendidas::double precision AS y_unidades_vendidas,
    h.x_precio_unitario_base::double precision AS x_precio_unitario_base,
    h.x_margen_relativo::double precision AS x_margen_relativo,
    h.x_stock_inicio_mes::double precision AS x_stock_inicio_mes,
    h.x_stock_minimo::double precision AS x_stock_minimo,
    (SELECT COUNT(*) FROM presentacion pr WHERE pr.id_producto = p.id_producto)::integer AS x_num_presentaciones,
    (SELECT COUNT(*) FROM producto_distribuidor pd WHERE pd.id_producto = p.id_producto)::integer AS x_num_distribuidores
FROM historico_demanda_mensual h
JOIN producto p ON p.id_producto = h.id_producto
JOIN local l ON l.id_local = h.id_local
ORDER BY h.num_mes, h.id_local, p.id_producto;

CREATE OR REPLACE FUNCTION cerrar_dia(
    p_fecha DATE,
    p_id_local INTEGER,
    p_id_trabajador INTEGER,
    p_efectivo_contado NUMERIC,
    p_observacion TEXT DEFAULT NULL
)
RETURNS TABLE (
    id_cierre INTEGER,
    total_sistema NUMERIC,
    diferencia NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(14, 2);
    v_dif NUMERIC(14, 2);
    v_id INTEGER;
BEGIN
    SELECT COALESCE(SUM(total), 0.00)
    INTO v_total
    FROM venta
    WHERE fecha::date = p_fecha
      AND id_local = p_id_local
      AND metodo_pago = 'Efectivo';

    v_dif := p_efectivo_contado - v_total;

    INSERT INTO cierre_caja (fecha, id_local, id_trabajador, efectivo_contado, total_sistema, diferencia, observacion)
    VALUES (p_fecha, p_id_local, p_id_trabajador, p_efectivo_contado, v_total, v_dif, p_observacion)
    RETURNING cierre_caja.id_cierre INTO v_id;

    RETURN QUERY SELECT v_id, v_total, v_dif;
END;
$$;

-- ============================================================================
-- 9. Permisos para app_empleado y app_admin
-- ============================================================================

REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO app_empleado, app_admin;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO app_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO app_admin;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO app_admin;

GRANT SELECT ON usuario, trabajador, local, cliente, distribuidor, producto,
    producto_distribuidor, presentacion, inventario, venta, detalle_venta,
    cierre_caja, v_stock, v_por_agotarse TO app_empleado;
GRANT INSERT, UPDATE ON venta, detalle_venta, inventario, cierre_caja TO app_empleado;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_empleado;
GRANT EXECUTE ON FUNCTION cerrar_dia(DATE, INTEGER, INTEGER, NUMERIC, TEXT) TO app_empleado;
