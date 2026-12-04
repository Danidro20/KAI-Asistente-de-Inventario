-- =====================================================================
-- FERRETERÍA · Modelo físico v6 (Base unificada mínima)
-- Basado en modelo_fisico_v6_3.sql con añadidos mínimos para
-- compatibilidad con datos_ejemplo_v6.sql y ferreteria_beta_seed_2.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. CATÁLOGOS BASE
-- ---------------------------------------------------------------------
CREATE TABLE unidad_medida (
    simbolo     VARCHAR(10) PRIMARY KEY,
    magnitud    VARCHAR(15) NOT NULL
                CHECK (magnitud IN ('conteo','volumen','peso','longitud')),
    descripcion VARCHAR(50) NOT NULL
);

CREATE TABLE local (
    id_local        INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre_local    VARCHAR(100) NOT NULL,
    direccion_local VARCHAR(150) NOT NULL
);

-- ---------------------------------------------------------------------
-- 2. CLIENTES (supertipo + 2 subtipos) Y FIDELIDAD
-- ---------------------------------------------------------------------
CREATE TABLE cliente (
    id_cliente     INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tipo           CHAR(1) NOT NULL CHECK (tipo IN ('N','E','C')),
    fecha_registro DATE NOT NULL DEFAULT CURRENT_DATE,
    cupo_credito   NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (cupo_credito >= 0)
);

CREATE TABLE cliente_persona_n (
    id_cliente         INT PRIMARY KEY REFERENCES cliente(id_cliente),
    nombre             VARCHAR(50)  NOT NULL,
    segundo_nombre     VARCHAR(50),
    apellido           VARCHAR(50)  NOT NULL,
    segundo_apellido   VARCHAR(50),
    tipo_documento     VARCHAR(5)   NOT NULL CHECK (tipo_documento IN ('CC','CE','TI','PP','PEP')),
    num_identificacion VARCHAR(20)  NOT NULL,
    celular            VARCHAR(15),
    telefono           VARCHAR(15),
    correo_personal    VARCHAR(100),
    direccion_cliente  VARCHAR(150),
    ciudad             VARCHAR(60),
    empleo             VARCHAR(80),
    UNIQUE (tipo_documento, num_identificacion)
);

CREATE TABLE cliente_empresa (
    id_cliente            INT PRIMARY KEY REFERENCES cliente(id_cliente),
    nit_cliente           VARCHAR(20)  NOT NULL UNIQUE,
    razon_social          VARCHAR(150) NOT NULL,
    nombre_comercial      VARCHAR(150),
    telefono              VARCHAR(15)  NOT NULL,
    correo_empresarial    VARCHAR(100) NOT NULL,
    direccion_empresarial VARCHAR(150) NOT NULL,
    ciudad                VARCHAR(60)  NOT NULL,
    nombre_contacto       VARCHAR(50),
    apellido_contacto     VARCHAR(50)
);

INSERT INTO cliente (tipo) VALUES ('C');

CREATE TABLE config_fidelidad (
    id               SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    activo           BOOLEAN       NOT NULL DEFAULT TRUE,
    monto_minimo     NUMERIC(14,2) NOT NULL DEFAULT 50000 CHECK (monto_minimo >= 0),
    pesos_por_punto  NUMERIC(14,2) NOT NULL DEFAULT 1000  CHECK (pesos_por_punto > 0),
    valor_punto      NUMERIC(14,2) NOT NULL DEFAULT 50    CHECK (valor_punto > 0),
    puntos_min_canje INT           NOT NULL DEFAULT 20    CHECK (puntos_min_canje >= 0)
);
INSERT INTO config_fidelidad DEFAULT VALUES;

-- ---------------------------------------------------------------------
-- 3. PERSONAL, ACCESO AL SISTEMA, DISTRIBUIDORES Y SUS CONTACTOS
-- ---------------------------------------------------------------------
CREATE TABLE trabajador (
    id_persona         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre             VARCHAR(50) NOT NULL,
    apellido           VARCHAR(50) NOT NULL,
    cedula             VARCHAR(15) NOT NULL UNIQUE,
    celular            VARCHAR(15) NOT NULL,
    correo_personal    VARCHAR(100) NOT NULL,
    nivel_administrativo CHAR(1) NOT NULL
                       CHECK (nivel_administrativo IN ('A','E')),
    id_local           INT NOT NULL REFERENCES local(id_local),
    area               VARCHAR(50),
    activo             BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE usuario (
    id_persona         INT PRIMARY KEY REFERENCES trabajador(id_persona),
    nombre_usuario     VARCHAR(40)  NOT NULL,
    clave_hash         VARCHAR(100) NOT NULL,
    debe_cambiar_clave BOOLEAN  NOT NULL DEFAULT TRUE,
    intentos_fallidos  SMALLINT NOT NULL DEFAULT 0 CHECK (intentos_fallidos >= 0),
    bloqueado_hasta    TIMESTAMP,
    ultimo_acceso      TIMESTAMP
);
CREATE UNIQUE INDEX ux_usuario_nombre ON usuario (lower(nombre_usuario));

CREATE TABLE config_seguridad (
    id                SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    codigo_salt       VARCHAR(40),
    codigo_hash       VARCHAR(64),
    intentos_fallidos SMALLINT NOT NULL DEFAULT 0 CHECK (intentos_fallidos >= 0),
    bloqueado_hasta   TIMESTAMP
);
INSERT INTO config_seguridad DEFAULT VALUES;

CREATE TABLE distribuidor (
    nit               VARCHAR(20)  PRIMARY KEY,
    razon_social      VARCHAR(150) NOT NULL,
    correo_empresa    VARCHAR(100),
    direccion_empresa VARCHAR(150),
    dias_credito      SMALLINT NOT NULL DEFAULT 30 CHECK (dias_credito >= 0)
);

INSERT INTO distribuidor (nit, razon_social, dias_credito) VALUES ('SIN-NIT', 'Proveedores informales (sin factura)', 0);

CREATE TABLE proveedor (
    id_persona      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre          VARCHAR(50) NOT NULL,
    apellido        VARCHAR(50) NOT NULL,
    celular         VARCHAR(15) NOT NULL,
    nit_empresa     VARCHAR(20) NOT NULL REFERENCES distribuidor(nit),
    rol             VARCHAR(50) NOT NULL,
    correo_personal VARCHAR(100),
    cedula          VARCHAR(15) UNIQUE
);

-- ---------------------------------------------------------------------
-- 4. PRODUCTOS, PRESENTACIONES E INVENTARIO POR LOCAL
-- ---------------------------------------------------------------------
CREATE TABLE producto (
    sku                    VARCHAR(20)  PRIMARY KEY,
    nombre_producto        VARCHAR(150) NOT NULL,
    marca_producto         VARCHAR(80) NOT NULL DEFAULT 'Generico',
    categoria_producto     VARCHAR(60)  NOT NULL,
    unidad_base            VARCHAR(10)  NOT NULL REFERENCES unidad_medida(simbolo),
    contenido_envase       NUMERIC(12,3) NOT NULL DEFAULT 1 CHECK (contenido_envase > 0),
    imagen_ruta            VARCHAR(300),
    garantia_dias          SMALLINT CHECK (garantia_dias > 0),
    garantia_defecto_fabrica BOOLEAN NOT NULL DEFAULT FALSE,
    costo_promedio         NUMERIC(14,4) NOT NULL DEFAULT 0 CHECK (costo_promedio >= 0)
);

CREATE TABLE producto_local (
    sku          VARCHAR(20)   NOT NULL REFERENCES producto(sku),
    id_local     INT           NOT NULL REFERENCES local(id_local),
    stock_actual NUMERIC(14,3) NOT NULL DEFAULT 0 CONSTRAINT ck_stock_no_negativo CHECK (stock_actual >= 0),
    stock_minimo NUMERIC(14,3) NOT NULL DEFAULT 0 CHECK (stock_minimo >= 0),
    PRIMARY KEY (sku, id_local)
);

CREATE TABLE presentacion (
    id_presentacion INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku             VARCHAR(20)   NOT NULL REFERENCES producto(sku),
    nombre          VARCHAR(120)  NOT NULL,
    cantidad_base   NUMERIC(12,3) NOT NULL CHECK (cantidad_base > 0),
    precio_venta    NUMERIC(14,2) CHECK (precio_venta >= 0),
    para_venta      BOOLEAN NOT NULL DEFAULT TRUE,
    para_compra     BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (sku, nombre),
    CONSTRAINT ck_precio_si_vende CHECK (NOT para_venta OR precio_venta IS NOT NULL)
);

-- ---------------------------------------------------------------------
-- 5. CATÁLOGOS DE LOS DISTRIBUIDORES
-- ---------------------------------------------------------------------
CREATE TABLE catalogo_item (
    id_item         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nit_empresa     VARCHAR(20)  NOT NULL REFERENCES distribuidor(nit),
    nombre_catalogo VARCHAR(200) NOT NULL,
    presentacion    VARCHAR(100) NOT NULL DEFAULT '',
    marca           VARCHAR(80) NOT NULL DEFAULT 'Generico',
    sku             VARCHAR(20) REFERENCES producto(sku),
    codigo_dist     VARCHAR(50),
    UNIQUE (nit_empresa, nombre_catalogo, presentacion)
);

CREATE TABLE catalogo_precio (
    id_item        INT  NOT NULL REFERENCES catalogo_item(id_item),
    fecha_vigencia DATE NOT NULL,
    precio         NUMERIC(14,2) NOT NULL CHECK (precio >= 0),
    PRIMARY KEY (id_item, fecha_vigencia)
);

-- ---------------------------------------------------------------------
-- 6. VENTAS
-- ---------------------------------------------------------------------
CREATE TABLE venta (
    id_venta          INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_local          INT NOT NULL REFERENCES local(id_local),
    id_cliente        INT NOT NULL DEFAULT 1 REFERENCES cliente(id_cliente),
    id_trabajador     INT NOT NULL REFERENCES trabajador(id_persona),
    fecha_venta       TIMESTAMP NOT NULL DEFAULT now(),
    medio_pago        VARCHAR(15) NOT NULL DEFAULT 'EFECTIVO'
                      CHECK (medio_pago IN ('EFECTIVO','TRANSFERENCIA','TARJETA','OTRO')),
    descuento_puntos  NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (descuento_puntos >= 0),
    total             NUMERIC(14,2),
    cerrada           BOOLEAN NOT NULL DEFAULT FALSE,
    anulada           BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_anulacion   TIMESTAMP,
    motivo_anulacion  VARCHAR(200),
    anulada_por       INT REFERENCES trabajador(id_persona),
    es_credito        BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_limite_pago DATE,
    CONSTRAINT ck_credito CHECK (NOT es_credito OR (id_cliente <> 1 AND fecha_limite_pago IS NOT NULL)),
    CONSTRAINT ck_total_al_cerrar CHECK (cerrada = (total IS NOT NULL)),
    CONSTRAINT ck_anulacion CHECK (anulada = (fecha_anulacion IS NOT NULL)
                                   AND (NOT anulada OR (cerrada AND motivo_anulacion IS NOT NULL AND anulada_por IS NOT NULL)))
);

CREATE TABLE documento_de_venta (
    id_doc            INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_venta          INT NOT NULL UNIQUE REFERENCES venta(id_venta),
    cliente           VARCHAR(150) NOT NULL,
    fecha_elaboracion DATE NOT NULL DEFAULT CURRENT_DATE,
    hora_elaboracion  TIME NOT NULL DEFAULT LOCALTIME(0),
    enviado           BOOLEAN NOT NULL DEFAULT FALSE,
    total             NUMERIC(14,2) NOT NULL CHECK (total >= 0),
    celular           VARCHAR(15),
    pdf_ruta          VARCHAR(300)
);

CREATE TABLE factura_electronica (
    id_factura          VARCHAR(20) PRIMARY KEY,
    id_venta            INT NOT NULL REFERENCES venta(id_venta),
    cufe                VARCHAR(100) UNIQUE,
    fecha_generacion    DATE NOT NULL,
    hora_generacion     TIME NOT NULL DEFAULT LOCALTIME(0),
    fecha_vencimiento   DATE,
    cc_nit_f_e          VARCHAR(20)  NOT NULL,
    cliente             VARCHAR(150) NOT NULL,
    telefono            VARCHAR(15)  NOT NULL,
    direccion           VARCHAR(150) NOT NULL,
    ciudad              VARCHAR(60)  NOT NULL,
    estado_dian         VARCHAR(10) NOT NULL DEFAULT 'PENDIENTE'
                        CHECK (estado_dian IN ('PENDIENTE','APROBADA','RECHAZADA')),
    fecha_envio_cliente TIMESTAMP,
    estado_aceptacion   VARCHAR(16) NOT NULL DEFAULT 'SIN_RESPUESTA'
                        CHECK (estado_aceptacion IN ('SIN_RESPUESTA','ACEPTADA_EXPRESA','ACEPTADA_TACITA','RECLAMADA')),
    anulada             BOOLEAN NOT NULL DEFAULT FALSE,
    impuestos           NUMERIC(14,2),
    total_a_pagar       NUMERIC(14,2) NOT NULL CHECK (total_a_pagar >= 0),
    xml_ruta            VARCHAR(300),
    pdf_ruta            VARCHAR(300),
    CONSTRAINT ck_cufe_si_aprobada CHECK (estado_dian <> 'APROBADA' OR cufe IS NOT NULL)
);
CREATE UNIQUE INDEX ux_fe_venta_vigente ON factura_electronica(id_venta) WHERE NOT anulada;

CREATE TABLE nota_credito (
    id_nota     VARCHAR(20) PRIMARY KEY,
    id_factura  VARCHAR(20) NOT NULL REFERENCES factura_electronica(id_factura),
    cude        VARCHAR(100) UNIQUE,
    fecha       DATE NOT NULL DEFAULT CURRENT_DATE,
    motivo      VARCHAR(200) NOT NULL,
    valor       NUMERIC(14,2) NOT NULL CHECK (valor > 0),
    estado_dian VARCHAR(10) NOT NULL DEFAULT 'PENDIENTE'
                CHECK (estado_dian IN ('PENDIENTE','APROBADA','RECHAZADA')),
    xml_ruta    VARCHAR(300),
    pdf_ruta    VARCHAR(300),
    CONSTRAINT ck_cude_si_aprobada CHECK (estado_dian <> 'APROBADA' OR cude IS NOT NULL)
);

CREATE TABLE venta_producto (
    id_venta        INT NOT NULL REFERENCES venta(id_venta),
    id_presentacion INT NOT NULL REFERENCES presentacion(id_presentacion),
    cantidad_venta  NUMERIC(12,3) NOT NULL CHECK (cantidad_venta > 0),
    precio_unitario NUMERIC(14,2) NOT NULL,
    costo_unitario  NUMERIC(14,4) NOT NULL,
    PRIMARY KEY (id_venta, id_presentacion)
);

CREATE TABLE abono_venta (
    id_abono_venta INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_venta       INT NOT NULL REFERENCES venta(id_venta),
    fecha_abono    DATE NOT NULL DEFAULT CURRENT_DATE,
    valor          NUMERIC(14,2) NOT NULL CHECK (valor > 0),
    medio_pago     VARCHAR(15) NOT NULL DEFAULT 'EFECTIVO'
                   CHECK (medio_pago IN ('EFECTIVO','TRANSFERENCIA','TARJETA','OTRO')),
    nota           VARCHAR(200)
);

-- ---------------------------------------------------------------------
-- 7. COMPRAS A DISTRIBUIDORES, GASTOS OPERATIVOS Y PAGO DE FACTURAS
-- ---------------------------------------------------------------------
CREATE TABLE factura_proveedor (
    id_factura_prov     INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cufe                VARCHAR(100) UNIQUE,
    numero_factura      VARCHAR(30)  NOT NULL,
    cc_nit_emisor       VARCHAR(20)  NOT NULL REFERENCES distribuidor(nit),
    cc_nit_adquiriente  VARCHAR(20)  NOT NULL,
    fecha_emision       DATE NOT NULL,
    fecha_vencimiento   DATE NOT NULL,
    recepcion_mercancia DATE NOT NULL DEFAULT CURRENT_DATE,
    iva                 NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (iva >= 0),
    total_f_p           NUMERIC(14,2) NOT NULL CHECK (total_f_p > 0),
    prioridad           SMALLINT NOT NULL DEFAULT 2 CHECK (prioridad BETWEEN 1 AND 3),
    xml_ruta            VARCHAR(300),
    pdf_ruta            VARCHAR(300),
    UNIQUE (cc_nit_emisor, numero_factura),
    CHECK (fecha_vencimiento >= fecha_emision)
);

CREATE TABLE abono_factura_proveedor (
    id_abono        INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_factura_prov INT NOT NULL REFERENCES factura_proveedor(id_factura_prov),
    fecha_abono     DATE NOT NULL DEFAULT CURRENT_DATE,
    valor           NUMERIC(14,2) NOT NULL CHECK (valor > 0),
    medio_pago      VARCHAR(20),
    nota            VARCHAR(200)
);

CREATE TABLE compra (
    id_compra       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_local        INT NOT NULL REFERENCES local(id_local),
    id_factura_prov INT REFERENCES factura_proveedor(id_factura_prov),
    id_proveedor    INT REFERENCES proveedor(id_persona),
    fecha_compra    DATE NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT ck_compra_origen CHECK (id_factura_prov IS NOT NULL OR id_proveedor IS NOT NULL)
);

CREATE TABLE compra_producto (
    id_compra       INT NOT NULL REFERENCES compra(id_compra),
    id_presentacion INT NOT NULL REFERENCES presentacion(id_presentacion),
    cantidad_compra NUMERIC(12,3) NOT NULL CHECK (cantidad_compra > 0),
    valor_unitario  NUMERIC(14,2) NOT NULL CHECK (valor_unitario >= 0),
    PRIMARY KEY (id_compra, id_presentacion)
);

CREATE TABLE gasto_operativo (
    id_gasto INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fecha    DATE NOT NULL,
    id_local INT NOT NULL REFERENCES local(id_local),
    concepto VARCHAR(200) NOT NULL,
    monto    NUMERIC(14,2) NOT NULL CHECK (monto >= 0)
);

-- ---------------------------------------------------------------------
-- 8. KARDEX DE INVENTARIO
-- ---------------------------------------------------------------------
CREATE TABLE movimiento_inventario (
    id_mov    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku       VARCHAR(20) NOT NULL REFERENCES producto(sku),
    id_local  INT NOT NULL REFERENCES local(id_local),
    fecha     TIMESTAMP   NOT NULL DEFAULT now(),
    tipo      VARCHAR(20) NOT NULL CHECK (tipo IN ('COMPRA','VENTA','AJUSTE','MERMA','DEVOLUCION','TRASLADO',
                                                   'GARANTIA_SALIDA','REPOSICION_GARANTIA','ANULACION')),
    cantidad  NUMERIC(14,3) NOT NULL CHECK (cantidad <> 0),
    id_venta  INT REFERENCES venta(id_venta),
    id_compra INT REFERENCES compra(id_compra),
    notas     VARCHAR(200),
    CHECK (id_venta IS NULL OR id_compra IS NULL),
    CHECK (tipo <> 'VENTA'  OR (id_venta  IS NOT NULL AND cantidad < 0)),
    CHECK (tipo <> 'COMPRA' OR (id_compra IS NOT NULL AND cantidad > 0)),
    CHECK (tipo <> 'MERMA'  OR cantidad < 0),
    CHECK (tipo <> 'DEVOLUCION' OR (id_venta IS NOT NULL AND cantidad > 0)),
    CHECK (tipo <> 'GARANTIA_SALIDA' OR cantidad < 0),
    CHECK (tipo <> 'REPOSICION_GARANTIA' OR cantidad > 0),
    CHECK (tipo <> 'ANULACION' OR (id_venta IS NOT NULL AND cantidad > 0))
);

-- ---------------------------------------------------------------------
-- 9. PUNTOS DE FIDELIDAD, DEVOLUCIONES, GARANTÍAS Y CIERRE DIARIO
-- ---------------------------------------------------------------------
CREATE TABLE puntos_cliente (
    id_mov_puntos INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_cliente    INT NOT NULL REFERENCES cliente(id_cliente),
    id_venta      INT REFERENCES venta(id_venta),
    fecha         TIMESTAMP NOT NULL DEFAULT now(),
    puntos        INT NOT NULL CHECK (puntos <> 0),
    tipo          VARCHAR(10) NOT NULL CHECK (tipo IN ('GANADO','CANJEADO','AJUSTE','VENCIDO')),
    nota          VARCHAR(200)
);

CREATE TABLE devolucion_venta (
    id_devolucion      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_venta           INT NOT NULL REFERENCES venta(id_venta),
    id_local           INT NOT NULL REFERENCES local(id_local),
    id_trabajador      INT NOT NULL REFERENCES trabajador(id_persona),
    fecha_devolucion   TIMESTAMP NOT NULL DEFAULT now(),
    motivo             VARCHAR(12) NOT NULL CHECK (motivo IN ('EQUIVOCACION','GARANTIA')),
    medio_pago         VARCHAR(15) NOT NULL DEFAULT 'EFECTIVO'
                       CHECK (medio_pago IN ('EFECTIVO','TRANSFERENCIA','TARJETA','OTRO')),
    excepcion_garantia BOOLEAN NOT NULL DEFAULT FALSE,
    id_nota            VARCHAR(20) REFERENCES nota_credito(id_nota),
    nota               VARCHAR(200)
);

CREATE TABLE devolucion_venta_producto (
    id_devolucion       INT NOT NULL REFERENCES devolucion_venta(id_devolucion),
    id_presentacion     INT NOT NULL REFERENCES presentacion(id_presentacion),
    cantidad            NUMERIC(12,3) NOT NULL CHECK (cantidad > 0),
    nit_distribuidor    VARCHAR(20) REFERENCES distribuidor(nit),
    descripcion_defecto VARCHAR(200),
    valor_reembolso     NUMERIC(14,2) NOT NULL,
    costo               NUMERIC(14,2) NOT NULL,
    PRIMARY KEY (id_devolucion, id_presentacion)
);

CREATE TABLE reclamo_garantia (
    id_reclamo       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nit_distribuidor VARCHAR(20)   NOT NULL REFERENCES distribuidor(nit),
    sku              VARCHAR(20)   NOT NULL REFERENCES producto(sku),
    id_local         INT           NOT NULL REFERENCES local(id_local),
    cantidad         NUMERIC(14,3) NOT NULL CHECK (cantidad > 0),
    id_devolucion    INT REFERENCES devolucion_venta(id_devolucion),
    descripcion      VARCHAR(200),
    costo_total      NUMERIC(14,2) NOT NULL CHECK (costo_total >= 0),
    fecha_reclamo    DATE NOT NULL DEFAULT CURRENT_DATE,
    estado           VARCHAR(10) NOT NULL DEFAULT 'ABIERTO'
                     CHECK (estado IN ('ABIERTO','REPUESTO','CREDITO','RECHAZADO')),
    fecha_resolucion DATE,
    valor_credito    NUMERIC(14,2) CHECK (valor_credito >= 0),
    CONSTRAINT ck_reclamo_resuelto CHECK ((estado = 'ABIERTO') = (fecha_resolucion IS NULL)),
    CONSTRAINT ck_reclamo_credito  CHECK ((estado = 'CREDITO')  = (valor_credito IS NOT NULL))
);

CREATE TABLE cierre_diario (
    id_cierre         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_local          INT  NOT NULL REFERENCES local(id_local),
    fecha             DATE NOT NULL,
    id_trabajador     INT  NOT NULL REFERENCES trabajador(id_persona),
    ingresos          NUMERIC(14,2) NOT NULL,
    utilidad_bruta    NUMERIC(14,2) NOT NULL,
    efectivo_esperado NUMERIC(14,2) NOT NULL,
    efectivo_contado  NUMERIC(14,2) NOT NULL CHECK (efectivo_contado >= 0),
    diferencia        NUMERIC(14,2) GENERATED ALWAYS AS (efectivo_contado - efectivo_esperado) STORED,
    nota              VARCHAR(300),
    fecha_cierre      TIMESTAMP NOT NULL DEFAULT now(),
    UNIQUE (id_local, fecha)
);

-- Histórico mensual para modelo analítico (alineado con SKU del modelo físico)
CREATE TABLE historico_demanda_mensual (
    id_registro            INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku                    VARCHAR(20) NOT NULL REFERENCES producto(sku),
    id_local               INT NOT NULL REFERENCES local(id_local),
    mes                    DATE NOT NULL,
    num_mes                INT NOT NULL,
    y_unidades_vendidas    NUMERIC(12,3) NOT NULL CHECK (y_unidades_vendidas > 0),
    x_precio_unitario_base NUMERIC(12,2) NOT NULL CHECK (x_precio_unitario_base > 0),
    x_margen_relativo      NUMERIC(8,4)  NOT NULL,
    x_stock_inicio_mes     NUMERIC(12,2) NOT NULL CHECK (x_stock_inicio_mes >= 0),
    x_stock_minimo         NUMERIC(12,2) NOT NULL CHECK (x_stock_minimo >= 0),
    x_num_distribuidores   INT NOT NULL DEFAULT 1 CHECK (x_num_distribuidores >= 0),
    UNIQUE (sku, id_local, mes)
);

-- Índices
CREATE INDEX ix_presentacion_sku   ON presentacion(sku);
CREATE INDEX ix_venta_fecha        ON venta(fecha_venta);
CREATE INDEX ix_venta_cliente      ON venta(id_cliente);
CREATE INDEX ix_venta_local        ON venta(id_local, fecha_venta);
CREATE INDEX ix_vp_presentacion    ON venta_producto(id_presentacion);
CREATE INDEX ix_cp_presentacion    ON compra_producto(id_presentacion);
CREATE INDEX ix_mov_sku_fecha      ON movimiento_inventario(sku, id_local, fecha);
CREATE INDEX ix_abono_factura      ON abono_factura_proveedor(id_factura_prov);
CREATE INDEX ix_abono_venta        ON abono_venta(id_venta);
CREATE INDEX ix_compra_proveedor   ON compra(id_proveedor);
CREATE INDEX ix_catitem_sku        ON catalogo_item(sku);
CREATE INDEX ix_puntos_cliente     ON puntos_cliente(id_cliente);
CREATE INDEX ix_devolucion_venta   ON devolucion_venta(id_venta);
CREATE INDEX ix_reclamo_estado     ON reclamo_garantia(estado, nit_distribuidor);
CREATE INDEX ix_hist_demanda_sku   ON historico_demanda_mensual(sku, id_local, mes);
CREATE UNIQUE INDEX ux_puntos_ganado_venta ON puntos_cliente(id_venta) WHERE tipo = 'GANADO';

INSERT INTO unidad_medida VALUES
 ('und'   ,'conteo'  ,'Unidad'),
 ('m'     ,'longitud','Metro'),
 ('galon' ,'volumen' ,'Galón'),
 ('l'     ,'volumen' ,'Litro'),
 ('kg'    ,'peso'    ,'Kilogramo'),
 ('lb'    ,'peso'    ,'Libra'),
 ('cunete','volumen' ,'Cuñete'),
 ('juego' ,'conteo'  ,'Juego');

-- =====================================================================
-- LÓGICA AUTOMÁTICA (triggers y funciones originales de modelo_fisico_v6)
-- =====================================================================
CREATE FUNCTION fn_mov_aplicar_stock() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE actual NUMERIC;
BEGIN
    INSERT INTO producto_local (sku, id_local) VALUES (NEW.sku, NEW.id_local) ON CONFLICT DO NOTHING;
    SELECT stock_actual INTO actual FROM producto_local
     WHERE sku = NEW.sku AND id_local = NEW.id_local FOR UPDATE;
    IF actual + NEW.cantidad < 0 THEN
        RAISE EXCEPTION 'Stock insuficiente de % en el local %: hay %, se intenta sacar %',
                        NEW.sku, NEW.id_local, actual, -NEW.cantidad;
    END IF;
    UPDATE producto_local SET stock_actual = actual + NEW.cantidad
     WHERE sku = NEW.sku AND id_local = NEW.id_local;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_mov_stock AFTER INSERT ON movimiento_inventario
    FOR EACH ROW EXECUTE FUNCTION fn_mov_aplicar_stock();

CREATE FUNCTION fn_vp_completar() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE pr presentacion%ROWTYPE;
BEGIN
    SELECT * INTO pr FROM presentacion WHERE id_presentacion = NEW.id_presentacion;
    IF (SELECT cerrada FROM venta WHERE id_venta = NEW.id_venta) THEN
        RAISE EXCEPTION 'La venta % ya está cerrada: no se le pueden agregar productos', NEW.id_venta;
    END IF;
    IF NOT pr.para_venta THEN
        RAISE EXCEPTION 'La presentación "%" no está habilitada para venta', pr.nombre;
    END IF;
    IF NEW.precio_unitario IS NULL THEN NEW.precio_unitario := pr.precio_venta; END IF;
    IF NEW.costo_unitario  IS NULL THEN
        SELECT costo_promedio * pr.cantidad_base INTO NEW.costo_unitario
        FROM producto WHERE sku = pr.sku;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_vp_completar BEFORE INSERT ON venta_producto
    FOR EACH ROW EXECUTE FUNCTION fn_vp_completar();

CREATE FUNCTION fn_vp_movimiento() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, id_venta)
    SELECT p.sku, v.id_local, 'VENTA', -NEW.cantidad_venta * p.cantidad_base, NEW.id_venta
    FROM presentacion p, venta v
    WHERE p.id_presentacion = NEW.id_presentacion AND v.id_venta = NEW.id_venta;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_vp_movimiento AFTER INSERT ON venta_producto
    FOR EACH ROW EXECUTE FUNCTION fn_vp_movimiento();

CREATE FUNCTION fn_cp_ingreso() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE pr presentacion%ROWTYPE; loc INT; st NUMERIC; cp NUMERIC; qty NUMERIC; costo_nuevo NUMERIC;
BEGIN
    SELECT * INTO pr FROM presentacion WHERE id_presentacion = NEW.id_presentacion;
    IF NOT pr.para_compra THEN
        RAISE EXCEPTION 'La presentación "%" no está habilitada para compra', pr.nombre;
    END IF;
    SELECT id_local INTO loc FROM compra WHERE id_compra = NEW.id_compra;
    qty         := NEW.cantidad_compra * pr.cantidad_base;
    costo_nuevo := NEW.valor_unitario / pr.cantidad_base;
    SELECT costo_promedio INTO cp FROM producto WHERE sku = pr.sku FOR UPDATE;
    SELECT COALESCE(SUM(stock_actual), 0) INTO st FROM producto_local WHERE sku = pr.sku;
    UPDATE producto
       SET costo_promedio = (st * cp + qty * costo_nuevo) / (st + qty)
     WHERE sku = pr.sku;
    INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, id_compra)
    VALUES (pr.sku, loc, 'COMPRA', qty, NEW.id_compra);
    RETURN NEW;
END $$;

CREATE TRIGGER trg_cp_ingreso AFTER INSERT ON compra_producto
    FOR EACH ROW EXECUTE FUNCTION fn_cp_ingreso();

CREATE FUNCTION fn_abono_validar() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE total NUMERIC; pagado NUMERIC;
BEGIN
    SELECT total_f_p INTO total FROM factura_proveedor WHERE id_factura_prov = NEW.id_factura_prov FOR UPDATE;
    SELECT COALESCE(SUM(valor),0) INTO pagado FROM abono_factura_proveedor WHERE id_factura_prov = NEW.id_factura_prov;
    IF pagado + NEW.valor > total THEN
        RAISE EXCEPTION 'El abono (%) supera el saldo pendiente (%)', NEW.valor, total - pagado;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_abono_validar BEFORE INSERT ON abono_factura_proveedor
    FOR EACH ROW EXECUTE FUNCTION fn_abono_validar();

CREATE FUNCTION fn_abono_venta_validar() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE v venta%ROWTYPE; pagado NUMERIC;
BEGIN
    SELECT * INTO v FROM venta WHERE id_venta = NEW.id_venta FOR UPDATE;
    IF v.anulada THEN RAISE EXCEPTION 'La venta % está anulada', NEW.id_venta; END IF;
    IF NOT v.es_credito THEN RAISE EXCEPTION 'La venta % no es a crédito', NEW.id_venta; END IF;
    IF NOT v.cerrada   THEN RAISE EXCEPTION 'La venta % todavía no está cerrada', NEW.id_venta; END IF;
    SELECT COALESCE(SUM(valor),0) INTO pagado FROM abono_venta WHERE id_venta = NEW.id_venta;
    IF pagado + NEW.valor > v.total THEN
        RAISE EXCEPTION 'El abono (%) supera el saldo pendiente (%)', NEW.valor, v.total - pagado;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_abono_venta_validar BEFORE INSERT ON abono_venta
    FOR EACH ROW EXECUTE FUNCTION fn_abono_venta_validar();

CREATE FUNCTION fn_compra_validar() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE nit_prov VARCHAR; nit_fact VARCHAR;
BEGIN
    IF NEW.id_factura_prov IS NOT NULL AND NEW.id_proveedor IS NOT NULL THEN
        SELECT nit_empresa   INTO nit_prov FROM proveedor         WHERE id_persona = NEW.id_proveedor;
        SELECT cc_nit_emisor INTO nit_fact FROM factura_proveedor WHERE id_factura_prov = NEW.id_factura_prov;
        IF nit_prov <> nit_fact THEN
            RAISE EXCEPTION 'El proveedor pertenece a % pero la factura la emitió %', nit_prov, nit_fact;
        END IF;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_compra_validar BEFORE INSERT OR UPDATE OF id_factura_prov, id_proveedor ON compra
    FOR EACH ROW EXECUTE FUNCTION fn_compra_validar();

CREATE FUNCTION cerrar_venta(p_id_venta INT, p_puntos_canje INT DEFAULT 0) RETURNS NUMERIC
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
    v venta%ROWTYPE; cfg config_fidelidad%ROWTYPE;
    subtotal NUMERIC; descuento NUMERIC := 0; total_pagar NUMERIC;
    saldo_puntos INT; ganados INT; cupo NUMERIC; deuda NUMERIC;
    aplica_puntos BOOLEAN;
BEGIN
    SELECT * INTO v FROM venta WHERE id_venta = p_id_venta FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'No existe la venta %', p_id_venta; END IF;
    IF v.cerrada THEN RAISE EXCEPTION 'La venta % ya está cerrada', p_id_venta; END IF;

    SELECT COALESCE(ROUND(SUM(cantidad_venta * precio_unitario), 2), 0) INTO subtotal
    FROM venta_producto WHERE id_venta = p_id_venta;
    IF subtotal = 0 THEN RAISE EXCEPTION 'La venta % no tiene productos', p_id_venta; END IF;

    SELECT * INTO cfg FROM config_fidelidad;
    aplica_puntos := cfg.activo AND v.id_cliente <> 1;

    IF p_puntos_canje > 0 THEN
        IF NOT aplica_puntos THEN RAISE EXCEPTION 'Este cliente no puede canjear puntos'; END IF;
        SELECT COALESCE(SUM(puntos),0) INTO saldo_puntos FROM puntos_cliente WHERE id_cliente = v.id_cliente;
        IF p_puntos_canje > saldo_puntos THEN RAISE EXCEPTION 'El cliente solo tiene % puntos', saldo_puntos; END IF;
        IF p_puntos_canje < cfg.puntos_min_canje THEN RAISE EXCEPTION 'El canje mínimo es de % puntos', cfg.puntos_min_canje; END IF;
        descuento := p_puntos_canje * cfg.valor_punto;
        IF descuento > subtotal THEN RAISE EXCEPTION 'El descuento (%) supera el valor de la compra (%)', descuento, subtotal; END IF;
    END IF;
    total_pagar := subtotal - descuento;

    IF v.es_credito THEN
        SELECT cupo_credito INTO cupo FROM cliente WHERE id_cliente = v.id_cliente;
        IF cupo <= 0 THEN RAISE EXCEPTION 'Este cliente no tiene crédito autorizado'; END IF;
        SELECT COALESCE(SUM(sv.total - COALESCE(ab.pagado, 0)), 0) INTO deuda
        FROM venta sv
        LEFT JOIN (SELECT id_venta, SUM(valor) AS pagado FROM abono_venta GROUP BY id_venta) ab
               ON ab.id_venta = sv.id_venta
        WHERE sv.id_cliente = v.id_cliente AND sv.es_credito AND sv.cerrada AND NOT sv.anulada;
        IF deuda + total_pagar > cupo THEN
            RAISE EXCEPTION 'Cupo de % superado: ya debe % y esta venta es de %', cupo, deuda, total_pagar;
        END IF;
    END IF;

    IF p_puntos_canje > 0 THEN
        INSERT INTO puntos_cliente (id_cliente, id_venta, puntos, tipo)
        VALUES (v.id_cliente, p_id_venta, -p_puntos_canje, 'CANJEADO');
    END IF;
    IF aplica_puntos AND NOT v.es_credito AND total_pagar >= cfg.monto_minimo THEN
        ganados := FLOOR(total_pagar / cfg.pesos_por_punto);
        IF ganados > 0 THEN
            INSERT INTO puntos_cliente (id_cliente, id_venta, puntos, tipo)
            VALUES (v.id_cliente, p_id_venta, ganados, 'GANADO');
        END IF;
    END IF;

    UPDATE venta SET descuento_puntos = descuento, total = total_pagar, cerrada = TRUE
     WHERE id_venta = p_id_venta;
    RETURN total_pagar;
END $$;

CREATE FUNCTION fn_abono_venta_puntos() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE v venta%ROWTYPE; cfg config_fidelidad%ROWTYPE; pagado NUMERIC; ganados INT;
BEGIN
    SELECT * INTO v FROM venta WHERE id_venta = NEW.id_venta;
    SELECT COALESCE(SUM(valor),0) INTO pagado FROM abono_venta WHERE id_venta = NEW.id_venta;
    IF pagado = v.total THEN
        SELECT * INTO cfg FROM config_fidelidad;
        IF cfg.activo AND v.id_cliente <> 1 AND v.total >= cfg.monto_minimo THEN
            ganados := FLOOR(v.total / cfg.pesos_por_punto);
            IF ganados > 0 THEN
                INSERT INTO puntos_cliente (id_cliente, id_venta, puntos, tipo, nota)
                VALUES (v.id_cliente, v.id_venta, ganados, 'GANADO', 'Venta fiada saldada');
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_abono_venta_puntos AFTER INSERT ON abono_venta
    FOR EACH ROW EXECUTE FUNCTION fn_abono_venta_puntos();

CREATE FUNCTION trasladar_stock(p_sku VARCHAR, p_desde INT, p_hacia INT, p_cantidad NUMERIC,
                                p_nota VARCHAR DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    IF p_desde = p_hacia THEN RAISE EXCEPTION 'El local de origen y el de destino son el mismo'; END IF;
    IF p_cantidad <= 0   THEN RAISE EXCEPTION 'La cantidad a trasladar debe ser positiva'; END IF;
    INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, notas)
    VALUES (p_sku, p_desde, 'TRASLADO', -p_cantidad, COALESCE(p_nota, 'Traslado hacia el local ' || p_hacia));
    INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, notas)
    VALUES (p_sku, p_hacia, 'TRASLADO',  p_cantidad, COALESCE(p_nota, 'Traslado desde el local ' || p_desde));
END $$;

CREATE FUNCTION fn_dia_cerrado_venta() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM cierre_diario WHERE id_local = NEW.id_local AND fecha = NEW.fecha_venta::date) THEN
        RAISE EXCEPTION 'El día % del local % ya está cerrado', NEW.fecha_venta::date, NEW.id_local;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_dia_cerrado_venta BEFORE INSERT ON venta
    FOR EACH ROW EXECUTE FUNCTION fn_dia_cerrado_venta();

CREATE FUNCTION fn_dia_cerrado_abono() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE loc INT;
BEGIN
    SELECT id_local INTO loc FROM venta WHERE id_venta = NEW.id_venta;
    IF EXISTS (SELECT 1 FROM cierre_diario WHERE id_local = loc AND fecha = NEW.fecha_abono) THEN
        RAISE EXCEPTION 'El día % del local % ya está cerrado', NEW.fecha_abono, loc;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_dia_cerrado_abono BEFORE INSERT ON abono_venta
    FOR EACH ROW EXECUTE FUNCTION fn_dia_cerrado_abono();

CREATE FUNCTION fn_nota_marca_anulada() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE fe factura_electronica%ROWTYPE; acreditado NUMERIC;
BEGIN
    SELECT * INTO fe FROM factura_electronica WHERE id_factura = NEW.id_factura FOR UPDATE;
    IF fe.estado_dian <> 'APROBADA' THEN
        RAISE EXCEPTION 'Solo se puede hacer nota crédito a una factura aprobada por la DIAN (la % está %)', fe.id_factura, fe.estado_dian;
    END IF;
    SELECT COALESCE(SUM(valor), 0) INTO acreditado FROM nota_credito
     WHERE id_factura = NEW.id_factura AND estado_dian = 'APROBADA';
    IF acreditado > fe.total_a_pagar THEN
        RAISE EXCEPTION 'Las notas crédito (%) superan el valor de la factura (%)', acreditado, fe.total_a_pagar;
    END IF;
    UPDATE factura_electronica SET anulada = (acreditado >= fe.total_a_pagar) WHERE id_factura = NEW.id_factura;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_nota_anulada AFTER INSERT OR UPDATE OF valor, estado_dian ON nota_credito
    FOR EACH ROW EXECUTE FUNCTION fn_nota_marca_anulada();

CREATE FUNCTION fn_dev_cabecera() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE v venta%ROWTYPE; pagado NUMERIC;
BEGIN
    SELECT * INTO v FROM venta WHERE id_venta = NEW.id_venta;
    IF NOT FOUND OR NOT v.cerrada THEN
        RAISE EXCEPTION 'Solo se pueden devolver productos de una venta cerrada';
    END IF;
    IF v.anulada THEN RAISE EXCEPTION 'La venta % está anulada: no admite devoluciones', NEW.id_venta; END IF;
    IF v.es_credito THEN
        SELECT COALESCE(SUM(valor), 0) INTO pagado FROM abono_venta WHERE id_venta = NEW.id_venta;
        IF pagado < v.total THEN
            RAISE EXCEPTION 'La venta % es fiada y todavía debe %: salden la deuda antes de registrar la devolución',
                            NEW.id_venta, v.total - pagado;
        END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM cierre_diario WHERE id_local = NEW.id_local AND fecha = NEW.fecha_devolucion::date) THEN
        RAISE EXCEPTION 'El día % del local % ya está cerrado', NEW.fecha_devolucion::date, NEW.id_local;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_dev_cabecera BEFORE INSERT ON devolucion_venta
    FOR EACH ROW EXECUTE FUNCTION fn_dev_cabecera();

CREATE FUNCTION fn_dev_linea_antes() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE d devolucion_venta%ROWTYPE; v venta%ROWTYPE; vp venta_producto%ROWTYPE; prod producto%ROWTYPE;
        subtotal NUMERIC; ya NUMERIC; dias INT;
BEGIN
    SELECT * INTO d FROM devolucion_venta WHERE id_devolucion = NEW.id_devolucion;
    SELECT * INTO v FROM venta WHERE id_venta = d.id_venta;
    SELECT * INTO vp FROM venta_producto WHERE id_venta = d.id_venta AND id_presentacion = NEW.id_presentacion;
    IF NOT FOUND THEN RAISE EXCEPTION 'Esa presentación no hace parte de la venta %', d.id_venta; END IF;

    SELECT COALESCE(SUM(l.cantidad), 0) INTO ya
      FROM devolucion_venta_producto l JOIN devolucion_venta x ON x.id_devolucion = l.id_devolucion
     WHERE x.id_venta = d.id_venta AND l.id_presentacion = NEW.id_presentacion;
    IF ya + NEW.cantidad > vp.cantidad_venta THEN
        RAISE EXCEPTION 'Se vendieron %, ya se devolvieron % y se intentan devolver %', vp.cantidad_venta, ya, NEW.cantidad;
    END IF;

    IF d.motivo = 'GARANTIA' THEN
        IF NEW.nit_distribuidor IS NULL THEN
            RAISE EXCEPTION 'En una garantía hay que indicar el distribuidor al que se le reclama';
        END IF;
        IF NOT d.excepcion_garantia THEN
            SELECT p.* INTO prod FROM producto p JOIN presentacion pr ON pr.sku = p.sku
             WHERE pr.id_presentacion = NEW.id_presentacion;
            dias := d.fecha_devolucion::date - v.fecha_venta::date;
            IF NOT ((prod.garantia_dias IS NOT NULL AND dias <= prod.garantia_dias) OR prod.garantia_defecto_fabrica) THEN
                RAISE EXCEPTION 'El producto % está fuera de garantía (% días desde la venta; plazo: %)',
                                prod.sku, dias, COALESCE(prod.garantia_dias::text, 'sin garantía por tiempo');
            END IF;
        END IF;
    ELSE
        NEW.nit_distribuidor := NULL;
    END IF;

    SELECT SUM(cantidad_venta * precio_unitario) INTO subtotal FROM venta_producto WHERE id_venta = d.id_venta;
    NEW.valor_reembolso := ROUND(NEW.cantidad * vp.precio_unitario / subtotal * v.total, 2);
    NEW.costo           := ROUND(NEW.cantidad * vp.costo_unitario, 2);
    RETURN NEW;
END $$;

CREATE TRIGGER trg_dev_linea_antes BEFORE INSERT ON devolucion_venta_producto
    FOR EACH ROW EXECUTE FUNCTION fn_dev_linea_antes();

CREATE FUNCTION fn_dev_linea_despues() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE d devolucion_venta%ROWTYPE; v venta%ROWTYPE; pr presentacion%ROWTYPE;
        qty NUMERIC; pu NUMERIC; subtotal NUMERIC; ganados NUMERIC; canjeados NUMERIC;
        quitar INT; devolver INT;
BEGIN
    SELECT * INTO d FROM devolucion_venta WHERE id_devolucion = NEW.id_devolucion;
    SELECT * INTO v FROM venta WHERE id_venta = d.id_venta;
    SELECT * INTO pr FROM presentacion WHERE id_presentacion = NEW.id_presentacion;
    qty := NEW.cantidad * pr.cantidad_base;

    INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, id_venta, notas)
    VALUES (pr.sku, d.id_local, 'DEVOLUCION', qty, d.id_venta, 'Devolución #' || d.id_devolucion);

    IF d.motivo = 'GARANTIA' THEN
        INSERT INTO reclamo_garantia (nit_distribuidor, sku, id_local, cantidad, id_devolucion, descripcion, costo_total)
        SELECT NEW.nit_distribuidor, pr.sku, d.id_local, qty, d.id_devolucion, NEW.descripcion_defecto,
               ROUND(qty * p.costo_promedio, 2)
        FROM producto p WHERE p.sku = pr.sku;
    END IF;

    IF v.id_cliente <> 1 THEN
        SELECT precio_unitario INTO pu FROM venta_producto WHERE id_venta = d.id_venta AND id_presentacion = NEW.id_presentacion;
        SELECT SUM(cantidad_venta * precio_unitario) INTO subtotal FROM venta_producto WHERE id_venta = d.id_venta;
        SELECT COALESCE(SUM(puntos), 0)  INTO ganados   FROM puntos_cliente WHERE id_venta = d.id_venta AND tipo = 'GANADO';
        SELECT COALESCE(-SUM(puntos), 0) INTO canjeados FROM puntos_cliente WHERE id_venta = d.id_venta AND tipo = 'CANJEADO';
        quitar := ROUND(ganados * (NEW.cantidad * pu / subtotal));
        devolver := ROUND(canjeados * (NEW.cantidad * pu / subtotal));
        IF quitar > 0 THEN
            INSERT INTO puntos_cliente (id_cliente, id_venta, puntos, tipo, nota)
            VALUES (v.id_cliente, d.id_venta, -quitar, 'AJUSTE', 'Devolución #' || d.id_devolucion || ': se restan los puntos ganados');
        END IF;
        IF devolver > 0 THEN
            INSERT INTO puntos_cliente (id_cliente, id_venta, puntos, tipo, nota)
            VALUES (v.id_cliente, d.id_venta, devolver, 'AJUSTE', 'Devolución #' || d.id_devolucion || ': se devuelven los puntos canjeados');
        END IF;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_dev_linea_despues AFTER INSERT ON devolucion_venta_producto
    FOR EACH ROW EXECUTE FUNCTION fn_dev_linea_despues();

CREATE FUNCTION fn_reclamo_abrir() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, notas)
    VALUES (NEW.sku, NEW.id_local, 'GARANTIA_SALIDA', -NEW.cantidad, 'Reclamo de garantía #' || NEW.id_reclamo);
    RETURN NEW;
END $$;

CREATE TRIGGER trg_reclamo_abrir AFTER INSERT ON reclamo_garantia
    FOR EACH ROW EXECUTE FUNCTION fn_reclamo_abrir();

CREATE FUNCTION fn_reclamo_antes_update() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    IF OLD.estado <> 'ABIERTO' THEN
        RAISE EXCEPTION 'El reclamo % ya fue resuelto (%) y no se puede modificar', OLD.id_reclamo, OLD.estado;
    END IF;
    IF NEW.sku <> OLD.sku OR NEW.id_local <> OLD.id_local OR NEW.cantidad <> OLD.cantidad THEN
        RAISE EXCEPTION 'No se puede cambiar el producto, el local ni la cantidad de un reclamo';
    END IF;
    IF NEW.estado <> 'ABIERTO' AND NEW.fecha_resolucion IS NULL THEN
        NEW.fecha_resolucion := CURRENT_DATE;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_reclamo_antes_update BEFORE UPDATE ON reclamo_garantia
    FOR EACH ROW EXECUTE FUNCTION fn_reclamo_antes_update();

CREATE FUNCTION fn_reclamo_resolver() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    IF NEW.estado = 'REPUESTO' THEN
        INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, notas)
        VALUES (NEW.sku, NEW.id_local, 'REPOSICION_GARANTIA', NEW.cantidad, 'Reclamo de garantía #' || NEW.id_reclamo);
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_reclamo_resolver AFTER UPDATE OF estado ON reclamo_garantia
    FOR EACH ROW WHEN (OLD.estado = 'ABIERTO' AND NEW.estado <> 'ABIERTO')
    EXECUTE FUNCTION fn_reclamo_resolver();

CREATE FUNCTION anular_venta(p_id_venta INT, p_motivo VARCHAR, p_id_trabajador INT, p_codigo VARCHAR DEFAULT NULL)
RETURNS TEXT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE v venta%ROWTYPE; cfg config_seguridad%ROWTYPE; pagado NUMERIC;
BEGIN
    IF NOT pg_has_role(session_user, 'rol_admin', 'member') THEN
        SELECT * INTO cfg FROM config_seguridad FOR UPDATE;
        IF cfg.codigo_hash IS NULL THEN
            RETURN 'SIN_CODIGO: la dueña todavía no ha definido el código de autorización';
        END IF;
        IF cfg.bloqueado_hasta IS NOT NULL AND cfg.bloqueado_hasta > now() THEN
            RETURN 'BLOQUEADO: demasiados intentos, vuelva a intentar después de las ' || to_char(cfg.bloqueado_hasta, 'HH24:MI');
        END IF;
        IF p_codigo IS NULL OR encode(sha256(convert_to(cfg.codigo_salt || p_codigo, 'UTF8')), 'hex') <> cfg.codigo_hash THEN
            IF cfg.intentos_fallidos + 1 >= 5 THEN
                UPDATE config_seguridad SET intentos_fallidos = 0, bloqueado_hasta = now() + interval '15 minutes';
            ELSE
                UPDATE config_seguridad SET intentos_fallidos = intentos_fallidos + 1;
            END IF;
            RETURN 'CODIGO_INCORRECTO';
        END IF;
        UPDATE config_seguridad SET intentos_fallidos = 0, bloqueado_hasta = NULL;
    END IF;

    IF p_motivo IS NULL OR length(trim(p_motivo)) = 0 THEN
        RAISE EXCEPTION 'Hay que indicar el motivo de la anulación';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM trabajador WHERE id_persona = p_id_trabajador AND activo) THEN
        RAISE EXCEPTION 'El trabajador % no existe o está inactivo', p_id_trabajador;
    END IF;
    SELECT * INTO v FROM venta WHERE id_venta = p_id_venta FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'No existe la venta %', p_id_venta; END IF;
    IF v.anulada  THEN RAISE EXCEPTION 'La venta % ya está anulada', p_id_venta; END IF;

    SELECT COALESCE(SUM(valor), 0) INTO pagado FROM abono_venta WHERE id_venta = p_id_venta;
    IF pagado > 0 THEN
        RAISE EXCEPTION 'La venta % ya tiene abonos por %: no se puede anular', p_id_venta, pagado;
    END IF;
    IF EXISTS (SELECT 1 FROM devolucion_venta WHERE id_venta = p_id_venta) THEN
        RAISE EXCEPTION 'La venta % ya tiene devoluciones: no se puede anular', p_id_venta;
    END IF;
    IF EXISTS (SELECT 1 FROM factura_electronica
                WHERE id_venta = p_id_venta AND estado_dian = 'APROBADA' AND NOT anulada) THEN
        RAISE EXCEPTION 'La venta % tiene factura electrónica aprobada: se corrige con una nota crédito, no se anula', p_id_venta;
    END IF;
    IF EXISTS (SELECT 1 FROM cierre_diario WHERE id_local = v.id_local AND fecha = v.fecha_venta::date) THEN
        RAISE EXCEPTION 'El día % del local % ya está cerrado: la dueña debe reabrirlo antes de anular', v.fecha_venta::date, v.id_local;
    END IF;

    INSERT INTO movimiento_inventario (sku, id_local, tipo, cantidad, id_venta, notas)
    SELECT sku, id_local, 'ANULACION', -cantidad, id_venta, 'Anulación de la venta #' || id_venta
    FROM movimiento_inventario WHERE id_venta = p_id_venta AND tipo = 'VENTA';

    INSERT INTO puntos_cliente (id_cliente, id_venta, puntos, tipo, nota)
    SELECT id_cliente, id_venta, -puntos, 'AJUSTE', 'Anulación de la venta #' || id_venta
    FROM puntos_cliente WHERE id_venta = p_id_venta AND tipo IN ('GANADO', 'CANJEADO');

    UPDATE venta SET anulada = TRUE, cerrada = TRUE, total = COALESCE(total, 0),
                     fecha_anulacion = now(), motivo_anulacion = p_motivo, anulada_por = p_id_trabajador
     WHERE id_venta = p_id_venta;
    RETURN 'OK';
END $$;

CREATE FUNCTION cambiar_codigo_anulacion(p_codigo VARCHAR) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE sal VARCHAR := replace(gen_random_uuid()::text, '-', '');
BEGIN
    IF NOT pg_has_role(session_user, 'rol_admin', 'member') THEN
        RAISE EXCEPTION 'Solo la dueña puede cambiar el código de autorización';
    END IF;
    IF p_codigo IS NULL OR length(p_codigo) < 6 THEN
        RAISE EXCEPTION 'El código debe tener al menos 6 caracteres';
    END IF;
    UPDATE config_seguridad
       SET codigo_salt = sal, codigo_hash = encode(sha256(convert_to(sal || p_codigo, 'UTF8')), 'hex'),
           intentos_fallidos = 0, bloqueado_hasta = NULL;
END $$;

CREATE FUNCTION cerrar_dia(p_id_local INT, p_fecha DATE, p_id_trabajador INT,
                           p_efectivo_contado NUMERIC, p_nota VARCHAR DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE ing NUMERIC; util NUMERIC; esperado NUMERIC;
BEGIN
    IF EXISTS (SELECT 1 FROM cierre_diario WHERE id_local = p_id_local AND fecha = p_fecha) THEN
        RAISE EXCEPTION 'El día % del local % ya está cerrado', p_fecha, p_id_local;
    END IF;
    IF EXISTS (SELECT 1 FROM venta WHERE id_local = p_id_local AND fecha_venta::date = p_fecha AND NOT cerrada) THEN
        RAISE EXCEPTION 'Hay ventas abiertas ese día: ciérrenlas (o anúlenlas) antes de cerrar el día';
    END IF;
    SELECT COALESCE(SUM(ingreso), 0), COALESCE(SUM(utilidad), 0) INTO ing, util
      FROM v_ingresos_caja WHERE id_local = p_id_local AND fecha = p_fecha;
    SELECT COALESCE(SUM(ingreso), 0) INTO esperado
      FROM v_ingresos_caja WHERE id_local = p_id_local AND fecha = p_fecha AND medio_pago = 'EFECTIVO';
    INSERT INTO cierre_diario (id_local, fecha, id_trabajador, ingresos, utilidad_bruta,
                               efectivo_esperado, efectivo_contado, nota)
    VALUES (p_id_local, p_fecha, p_id_trabajador, ing, util, esperado, p_efectivo_contado, p_nota);
END $$;

-- =====================================================================
-- VISTAS (originales de modelo_fisico_v6 + v_datos_modelo_a)
-- =====================================================================
CREATE VIEW v_stock AS
SELECT pl.sku, p.nombre_producto, pl.id_local, l.nombre_local, p.unidad_base,
       pl.stock_actual, pl.stock_minimo,
       FLOOR(pl.stock_actual / p.contenido_envase)  AS envases_enteros,
       MOD(pl.stock_actual, p.contenido_envase)     AS fraccion_abierta,
       CASE WHEN pl.stock_actual = 0                                         THEN 'AGOTADO'
            WHEN pl.stock_minimo > 0 AND pl.stock_actual <= pl.stock_minimo  THEN 'COMPRAR'
            ELSE 'OK' END AS estado
FROM producto_local pl
JOIN producto p ON p.sku = pl.sku
JOIN local l    ON l.id_local = pl.id_local;

CREATE VIEW v_stock_total AS
SELECT p.sku, p.nombre_producto, p.unidad_base, COALESCE(SUM(pl.stock_actual), 0) AS stock_total
FROM producto p LEFT JOIN producto_local pl ON pl.sku = p.sku
GROUP BY p.sku, p.nombre_producto, p.unidad_base;

CREATE VIEW v_por_agotarse AS
SELECT * FROM v_stock WHERE estado <> 'OK' ORDER BY nombre_local, estado, nombre_producto;

CREATE VIEW v_costo_venta AS
SELECT v.id_venta, v.total,
       ROUND(SUM(vp.cantidad_venta * vp.costo_unitario), 2) AS costo
FROM venta v JOIN venta_producto vp ON vp.id_venta = v.id_venta
WHERE v.cerrada AND NOT v.anulada
GROUP BY v.id_venta, v.total;

CREATE VIEW v_ingresos_caja AS
SELECT v.fecha_venta::date AS fecha, v.id_local, 'VENTA'::text AS origen, v.id_venta,
       v.medio_pago::text AS medio_pago,
       c.total AS ingreso, c.costo AS costo_asociado, c.total - c.costo AS utilidad
FROM venta v JOIN v_costo_venta c ON c.id_venta = v.id_venta
WHERE NOT v.es_credito
UNION ALL
SELECT a.fecha_abono, v.id_local, 'ABONO'::text, a.id_venta,
       a.medio_pago::text,
       a.valor,
       ROUND(a.valor * c.costo / c.total, 2),
       a.valor - ROUND(a.valor * c.costo / c.total, 2)
FROM abono_venta a
JOIN venta v         ON v.id_venta = a.id_venta
JOIN v_costo_venta c ON c.id_venta = a.id_venta
UNION ALL
SELECT d.fecha_devolucion::date, d.id_local, 'DEVOLUCION'::text, d.id_venta,
       d.medio_pago::text,
       -l.reembolso, -l.costo, -l.reembolso + l.costo
FROM devolucion_venta d
JOIN (SELECT id_devolucion, SUM(valor_reembolso) AS reembolso, SUM(costo) AS costo
      FROM devolucion_venta_producto GROUP BY id_devolucion) l ON l.id_devolucion = d.id_devolucion;

CREATE VIEW v_egresos_proveedores AS
SELECT fecha_abono AS fecha, 'ABONO_FACTURA'::text AS origen, valor
FROM abono_factura_proveedor
UNION ALL
SELECT c.fecha_compra, 'COMPRA_SIN_FACTURA'::text, ROUND(SUM(cp.cantidad_compra * cp.valor_unitario), 2)
FROM compra c JOIN compra_producto cp ON cp.id_compra = c.id_compra
WHERE c.id_factura_prov IS NULL
GROUP BY c.id_compra, c.fecha_compra;

CREATE VIEW v_perdidas_garantia AS
SELECT fecha_resolucion AS fecha, id_reclamo, nit_distribuidor, sku, estado,
       costo_total - COALESCE(valor_credito, 0) AS perdida
FROM reclamo_garantia
WHERE estado IN ('CREDITO', 'RECHAZADO');

CREATE VIEW v_balance_diario AS
WITH dias AS (
    SELECT fecha FROM v_ingresos_caja
    UNION SELECT fecha FROM v_egresos_proveedores
    UNION SELECT fecha FROM v_perdidas_garantia
    UNION SELECT fecha_venta::date FROM venta WHERE es_credito AND cerrada AND NOT anulada
    UNION SELECT fecha_compra FROM compra
), ing AS (
    SELECT fecha, SUM(ingreso) AS ingresos,
           SUM(ingreso) FILTER (WHERE origen = 'VENTA')      AS de_contado,
           SUM(ingreso) FILTER (WHERE origen = 'ABONO')      AS de_abonos,
           SUM(ingreso) FILTER (WHERE origen = 'DEVOLUCION') AS devoluciones,
           SUM(costo_asociado) AS costo_vendido,
           SUM(utilidad)       AS utilidad_bruta
    FROM v_ingresos_caja GROUP BY fecha
), perd AS (
    SELECT fecha, SUM(perdida) AS perdidas_garantia FROM v_perdidas_garantia GROUP BY fecha
), fiado AS (
    SELECT fecha_venta::date AS fecha, SUM(total) AS fiado_del_dia
    FROM venta WHERE es_credito AND cerrada AND NOT anulada GROUP BY 1
), comp AS (
    SELECT c.fecha_compra AS fecha, ROUND(SUM(cp.cantidad_compra * cp.valor_unitario), 2) AS compras_mercancia
    FROM compra c JOIN compra_producto cp ON cp.id_compra = c.id_compra GROUP BY 1
), egr AS (
    SELECT fecha, SUM(valor) AS pagos_proveedores FROM v_egresos_proveedores GROUP BY fecha
)
SELECT d.fecha,
       COALESCE(ing.ingresos, 0)           AS ingresos,
       COALESCE(ing.de_contado, 0)         AS de_contado,
       COALESCE(ing.de_abonos, 0)          AS de_abonos,
       COALESCE(ing.devoluciones, 0)       AS devoluciones,
       COALESCE(ing.costo_vendido, 0)      AS costo_vendido,
       COALESCE(ing.utilidad_bruta, 0)     AS utilidad_bruta,
       COALESCE(perd.perdidas_garantia, 0) AS perdidas_garantia,
       COALESCE(ing.utilidad_bruta, 0) - COALESCE(perd.perdidas_garantia, 0) AS utilidad_neta,
       COALESCE(fiado.fiado_del_dia, 0)    AS fiado_del_dia,
       COALESCE(comp.compras_mercancia, 0) AS compras_mercancia,
       COALESCE(egr.pagos_proveedores, 0)  AS pagos_proveedores,
       COALESCE(ing.ingresos, 0) - COALESCE(egr.pagos_proveedores, 0) AS flujo_neto
FROM dias d
LEFT JOIN ing   ON ing.fecha   = d.fecha
LEFT JOIN perd  ON perd.fecha  = d.fecha
LEFT JOIN fiado ON fiado.fecha = d.fecha
LEFT JOIN comp  ON comp.fecha  = d.fecha
LEFT JOIN egr   ON egr.fecha   = d.fecha
ORDER BY d.fecha;

CREATE VIEW v_balance_mensual AS
SELECT date_trunc('month', fecha)::date AS mes,
       SUM(ingresos)          AS ingresos,
       SUM(devoluciones)      AS devoluciones,
       SUM(costo_vendido)     AS costo_vendido,
       SUM(utilidad_bruta)    AS utilidad_bruta,
       SUM(perdidas_garantia) AS perdidas_garantia,
       SUM(utilidad_neta)     AS utilidad_neta,
       CASE WHEN SUM(costo_vendido) > 0
            THEN ROUND(100 * SUM(utilidad_bruta) / SUM(costo_vendido), 1) END AS margen_sobre_costo_pct,
       SUM(fiado_del_dia)     AS fiado_del_mes,
       SUM(compras_mercancia) AS compras_mercancia,
       SUM(pagos_proveedores) AS pagos_proveedores,
       SUM(flujo_neto)        AS flujo_neto
FROM v_balance_diario
GROUP BY 1
ORDER BY 1;

CREATE VIEW v_reclamos_abiertos AS
SELECT r.id_reclamo, d.razon_social AS distribuidor, p.nombre_producto, r.cantidad, r.descripcion,
       r.fecha_reclamo, CURRENT_DATE - r.fecha_reclamo AS dias_abierto, r.costo_total
FROM reclamo_garantia r
JOIN distribuidor d ON d.nit = r.nit_distribuidor
JOIN producto p     ON p.sku = r.sku
WHERE r.estado = 'ABIERTO'
ORDER BY r.fecha_reclamo;

CREATE VIEW v_devoluciones_sin_nota AS
SELECT dv.id_devolucion, dv.id_venta, dv.fecha_devolucion::date AS fecha, fe.id_factura,
       (SELECT SUM(l.valor_reembolso) FROM devolucion_venta_producto l
         WHERE l.id_devolucion = dv.id_devolucion) AS valor_devuelto
FROM devolucion_venta dv
JOIN factura_electronica fe ON fe.id_venta = dv.id_venta AND NOT fe.anulada AND fe.estado_dian = 'APROBADA'
WHERE dv.id_nota IS NULL
ORDER BY dv.fecha_devolucion;

CREATE VIEW v_facturas_por_pagar AS
SELECT f.id_factura_prov, d.razon_social AS distribuidor, f.numero_factura,
       f.fecha_vencimiento, f.prioridad, f.total_f_p,
       COALESCE(SUM(a.valor), 0)                    AS abonado,
       f.total_f_p - COALESCE(SUM(a.valor), 0)      AS saldo,
       f.fecha_vencimiento - CURRENT_DATE           AS dias_para_vencer,
       CASE WHEN f.fecha_vencimiento < CURRENT_DATE            THEN 'VENCIDA'
            WHEN f.fecha_vencimiento - CURRENT_DATE <= 7       THEN 'VENCE PRONTO'
            ELSE 'AL DIA' END                       AS estado
FROM factura_proveedor f
JOIN distribuidor d ON d.nit = f.cc_nit_emisor
LEFT JOIN abono_factura_proveedor a ON a.id_factura_prov = f.id_factura_prov
GROUP BY f.id_factura_prov, d.razon_social
HAVING f.total_f_p - COALESCE(SUM(a.valor), 0) > 0
ORDER BY (f.fecha_vencimiento < CURRENT_DATE) DESC, f.prioridad, f.fecha_vencimiento;

CREATE VIEW v_cuentas_por_cobrar AS
SELECT v.id_venta, v.fecha_venta::date AS fecha_venta,
       COALESCE(p.nombre || ' ' || p.apellido, e.razon_social) AS cliente,
       v.total, COALESCE(SUM(a.valor), 0) AS abonado,
       v.total - COALESCE(SUM(a.valor), 0)   AS saldo,
       v.fecha_limite_pago,
       v.fecha_limite_pago - CURRENT_DATE    AS dias_para_vencer,
       CASE WHEN v.fecha_limite_pago < CURRENT_DATE       THEN 'VENCIDA'
            WHEN v.fecha_limite_pago - CURRENT_DATE <= 7  THEN 'VENCE PRONTO'
            ELSE 'AL DIA' END                AS estado
FROM venta v
LEFT JOIN cliente_persona_n p ON p.id_cliente = v.id_cliente
LEFT JOIN cliente_empresa   e ON e.id_cliente = v.id_cliente
LEFT JOIN abono_venta       a ON a.id_venta   = v.id_venta
WHERE v.es_credito AND v.cerrada AND NOT v.anulada
GROUP BY v.id_venta, p.nombre, p.apellido, e.razon_social
HAVING v.total - COALESCE(SUM(a.valor), 0) > 0
ORDER BY (v.fecha_limite_pago < CURRENT_DATE) DESC, v.fecha_limite_pago;

CREATE VIEW v_puntos_cliente AS
SELECT c.id_cliente,
       COALESCE(p.nombre || ' ' || p.apellido, e.razon_social) AS cliente,
       COALESCE(SUM(pc.puntos), 0) AS puntos_disponibles
FROM cliente c
LEFT JOIN cliente_persona_n p ON p.id_cliente = c.id_cliente
LEFT JOIN cliente_empresa   e ON e.id_cliente = c.id_cliente
LEFT JOIN puntos_cliente   pc ON pc.id_cliente = c.id_cliente
WHERE c.tipo <> 'C'
GROUP BY c.id_cliente, p.nombre, p.apellido, e.razon_social;

CREATE VIEW v_catalogo_vigente AS
SELECT DISTINCT ON (ci.id_item)
       ci.id_item, ci.sku, ci.nombre_catalogo, ci.presentacion,
       d.razon_social AS distribuidor, cp.precio, cp.fecha_vigencia
FROM catalogo_item ci
JOIN distribuidor d     ON d.nit = ci.nit_empresa
JOIN catalogo_precio cp ON cp.id_item = ci.id_item
ORDER BY ci.id_item, cp.fecha_vigencia DESC;

CREATE VIEW v_datos_modelo_a AS
SELECT
    p.sku,
    p.nombre_producto,
    p.categoria_producto,
    h.id_local,
    l.nombre_local,
    to_char(h.mes, 'YYYY-MM-DD') AS mes,
    h.num_mes,
    h.y_unidades_vendidas::double precision    AS y_unidades_vendidas,
    h.x_precio_unitario_base::double precision AS x_precio_unitario_base,
    h.x_margen_relativo::double precision      AS x_margen_relativo,
    h.x_stock_inicio_mes::double precision     AS x_stock_inicio_mes,
    h.x_stock_minimo::double precision         AS x_stock_minimo,
    (SELECT COUNT(*)::integer FROM presentacion pr WHERE pr.sku = p.sku) AS x_num_presentaciones,
    h.x_num_distribuidores::integer            AS x_num_distribuidores
FROM historico_demanda_mensual h
JOIN producto p ON p.sku = h.sku
JOIN local l    ON l.id_local = h.id_local
ORDER BY h.num_mes, h.id_local, p.sku;

CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS unaccent;

-- =====================================================================
-- PERMISOS Y ROLES
-- =====================================================================
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_admin')    THEN CREATE ROLE rol_admin    NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_empleado') THEN CREATE ROLE rol_empleado NOLOGIN; END IF;
END $$;

GRANT USAGE ON SCHEMA public TO rol_admin, rol_empleado;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

GRANT ALL PRIVILEGES ON ALL TABLES    IN SCHEMA public TO rol_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO rol_admin;
GRANT EXECUTE        ON ALL FUNCTIONS IN SCHEMA public TO rol_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO rol_admin;

GRANT SELECT (sku, nombre_producto, marca_producto, categoria_producto, unidad_base, contenido_envase, imagen_ruta,
              garantia_dias, garantia_defecto_fabrica)
      ON producto TO rol_empleado;
GRANT SELECT ON presentacion, unidad_medida, producto_local, local, v_stock, v_stock_total,
                v_por_agotarse, v_puntos_cliente, v_catalogo_vigente, catalogo_item, distribuidor,
                proveedor, cliente_persona_n, cliente_empresa, config_fidelidad TO rol_empleado;
GRANT SELECT (id_cliente, tipo, fecha_registro) ON cliente TO rol_empleado;
GRANT SELECT, INSERT ON cliente_persona_n, cliente_empresa TO rol_empleado;
GRANT INSERT (tipo) ON cliente TO rol_empleado;
GRANT SELECT (id_persona, nombre, apellido, nivel_administrativo, id_local, activo)
      ON trabajador TO rol_empleado;
GRANT SELECT (id_persona, nombre_usuario, clave_hash, debe_cambiar_clave, intentos_fallidos, bloqueado_hasta, ultimo_acceso)
      ON usuario TO rol_empleado;
GRANT SELECT (id_cierre, id_local, fecha, id_trabajador, efectivo_contado, diferencia, nota, fecha_cierre)
      ON cierre_diario TO rol_empleado;
GRANT INSERT (id_local, id_cliente, id_trabajador, medio_pago) ON venta TO rol_empleado;
GRANT SELECT (id_venta, id_local, id_cliente, id_trabajador, fecha_venta, total, cerrada, anulada) ON venta TO rol_empleado;
GRANT INSERT (id_venta, id_presentacion, cantidad_venta) ON venta_producto TO rol_empleado;
GRANT SELECT (id_venta, id_presentacion, cantidad_venta, precio_unitario) ON venta_producto TO rol_empleado;
GRANT SELECT, INSERT ON documento_de_venta TO rol_empleado;
GRANT EXECUTE ON FUNCTION cerrar_venta(INT, INT) TO rol_empleado;
GRANT EXECUTE ON FUNCTION cerrar_dia(INT, DATE, INT, NUMERIC, VARCHAR) TO rol_empleado;
GRANT EXECUTE ON FUNCTION anular_venta(INT, VARCHAR, INT, VARCHAR) TO rol_empleado;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_admin') THEN
        CREATE ROLE app_admin LOGIN PASSWORD 'P4-Z{&X,KQU8DQ{H8' IN ROLE rol_admin;
    ELSE
        ALTER ROLE app_admin WITH LOGIN PASSWORD 'P4-Z{&X,KQU8DQ{H8';
        GRANT rol_admin TO app_admin;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_empleado') THEN
        CREATE ROLE app_empleado LOGIN PASSWORD 'K&TAS@LPU' IN ROLE rol_empleado;
    ELSE
        ALTER ROLE app_empleado WITH LOGIN PASSWORD 'K&TAS@LPU';
        GRANT rol_empleado TO app_empleado;
    END IF;
END $$;