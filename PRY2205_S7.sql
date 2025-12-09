-- =================== --
--   Etapa 1 : CASOS   --
-- =================== --
-- =================================================================== --
-- Caso 1 : Bonificación de Trabajadores
-- Limpieza script
-- 1. Borrar los datos "desordenados" de la tabla
DELETE FROM DETALLE_BONIFICACIONES_TRABAJADOR;

-- 2. Borrar la secuencia que ya avanzó
DROP SEQUENCE SEQ_DET_BONIF;

-- 3. Crear la secuencia de nuevo (para que empiece en 100 otra vez)
CREATE SEQUENCE SEQ_DET_BONIF START WITH 100 INCREMENT BY 10;

-- Confirmar limpieza
COMMIT;

-- Creación de Sinónimos Privados según requerimiento
CREATE OR REPLACE SYNONYM SYN_TRABAJADOR FOR TRABAJADOR;
CREATE OR REPLACE SYNONYM SYN_BONO_ANT FOR BONO_ANTIGUEDAD;
CREATE OR REPLACE SYNONYM SYN_TICKETS FOR TICKETS_CONCIERTO;

-- Insercion Masiva
INSERT INTO DETALLE_BONIFICACIONES_TRABAJADOR (
    NUM, RUT, NOMBRE_TRABAJADOR, SUELDO_BASE, NUM_TICKET, DIRECCION, 
    SISTEMA_SALUD, MONTO, BONIF_X_TICKET, SIMULACION_X_TICKET, SIMULACION_ANTIGUEDAD
)
SELECT 
    SEQ_DET_BONIF.NEXTVAL, 
    x.* FROM (
    SELECT 
        TO_CHAR(t.numrut) || '-' || t.dvrut AS RUT,
        INITCAP(t.nombre || ' ' || t.appaterno || ' ' || t.apmaterno) AS NOMBRE_TRABAJADOR,
        TO_CHAR(t.sueldo_base, '$9G999G999') AS SUELDO_BASE,
        NVL(TO_CHAR(tc.nro_ticket), 'No hay info') AS NUM_TICKET,
        t.direccion AS DIRECCION,
        i.nombre_isapre AS SISTEMA_SALUD,
        TO_CHAR(NVL(tc.monto_ticket, 0), '$9G999G999') AS MONTO,
        TO_CHAR(ROUND(
            CASE 
                WHEN tc.monto_ticket > 100000 THEN tc.monto_ticket * 0.07
                WHEN tc.monto_ticket > 50000 THEN tc.monto_ticket * 0.05
                ELSE 0
            END
        ), '$9G999G999') AS BONIF_X_TICKET,
        TO_CHAR(ROUND(
            t.sueldo_base + 
            CASE 
                WHEN tc.monto_ticket > 100000 THEN tc.monto_ticket * 0.07
                WHEN tc.monto_ticket > 50000 THEN tc.monto_ticket * 0.05
                ELSE 0
            END
        ), '$9G999G999') AS SIMULACION_X_TICKET,
        TO_CHAR(ROUND(
            t.sueldo_base * (1 + ba.porcentaje)
        ), '$9G999G999') AS SIMULACION_ANTIGUEDAD
    FROM SYN_TRABAJADOR t
    JOIN ISAPRE i ON t.cod_isapre = i.cod_isapre
    LEFT JOIN SYN_TICKETS tc ON t.numrut = tc.numrut_t
    JOIN SYN_BONO_ANT ba ON TRUNC(MONTHS_BETWEEN(SYSDATE, t.fecing)/12) 
         BETWEEN ba.limite_inferior AND ba.limite_superior
    WHERE 
        i.porc_descto_isapre > 4
        AND TRUNC(MONTHS_BETWEEN(SYSDATE, t.fecnac)/12) < 50
    ORDER BY NVL(tc.monto_ticket, 0) DESC, NOMBRE_TRABAJADOR ASC
) x;

COMMIT;

SELECT * FROM DETALLE_BONIFICACIONES_TRABAJADOR ORDER BY NUM ASC;

-- =================================================================== --
-- Caso 2 : Vistas
-- 1. Crear Sinónimos adicionales requeridos para este caso
CREATE OR REPLACE SYNONYM SYN_BONO_ESC FOR BONO_ESCOLAR;
CREATE OR REPLACE SYNONYM SYN_ASIG_FAM FOR ASIGNACION_FAMILIAR;

-- 2. Crear la Vista V_AUMENTOS_ESTUDIOS
CREATE OR REPLACE VIEW V_AUMENTOS_ESTUDIOS AS
SELECT 
    TO_CHAR(t.numrut, '99G999G999') AS RUT_TRABAJADOR,
    INITCAP(t.nombre || ' ' || t.appaterno || ' ' || t.apmaterno) AS TRABAJADOR,
    be.descrip AS DESCRIP,
    LPAD(be.porc_bono, 7, '0') AS PCT_ESTUDIOS,
    t.sueldo_base AS SUELDO_ACTUAL,
    ROUND(t.sueldo_base * (be.porc_bono / 100)) AS AUMENTO,
    ROUND(t.sueldo_base * (1 + (be.porc_bono / 100))) AS SUELDO_AUMENTADO
FROM SYN_TRABAJADOR t
JOIN SYN_BONO_ESC be ON t.id_escolaridad_t = be.id_escolar
JOIN TIPO_TRABAJADOR tt ON t.id_categoria_t = tt.id_categoria
WHERE 
    UPPER(tt.desc_categoria) = 'CAJERO' 
    OR t.numrut IN (
        SELECT numrut_t 
        FROM SYN_ASIG_FAM 
        GROUP BY numrut_t 
        HAVING COUNT(*) IN (1, 2)
    )
ORDER BY 
    be.porc_bono ASC, 
    TRABAJADOR ASC;
    
SELECT * FROM V_AUMENTOS_ESTUDIOS;

-- =================================================================== --
-- Etapa 2 : Optimización de Consultas
-- =================================================================== --
-- Creación del Índice Basado en Función, mostrando resultado en UPPER(apmaterno)
CREATE INDEX IDX_TRABAJADOR_APM_UPPER 
ON TRABAJADOR(UPPER(apmaterno));

-- Validación (Buscar por apellido Materno "CASTILLO")
SELECT numrut, fecnac, t.nombre, appaterno, t.apmaterno
FROM trabajador t JOIN isapre i ON ( i.cod_isapre = t.cod_isapre )
WHERE UPPER(t.apmaterno) = 'CASTILLO'
ORDER BY 3;