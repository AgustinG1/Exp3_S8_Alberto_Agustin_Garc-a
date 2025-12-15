/*
  EVALUACIÓN SUMATIVA SEMANA 8
  Asignatura: Consulta de Bases de Datos
  Alumno: Alberto Agustin Garcia
*/

ALTER SESSION SET NLS_DATE_FORMAT = 'DD/MM/RRRR';

--------------------------------------------------------------------------------
-- BLOQUE 1: USUARIO ADMIN / LOCALDB
--------------------------------------------------------------------------------

BEGIN
    EXECUTE IMMEDIATE '
        CREATE USER PRY2205_USER1 IDENTIFIED BY "Duoc.2024"
        DEFAULT TABLESPACE USERS
        QUOTA UNLIMITED ON USERS';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1920 THEN RAISE; END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE '
        CREATE USER PRY2205_USER2 IDENTIFIED BY "Duoc.2024"
        DEFAULT TABLESPACE USERS
        QUOTA UNLIMITED ON USERS';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1920 THEN RAISE; END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'CREATE ROLE PRY2205_ROL_D';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1921 THEN RAISE; END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'CREATE ROLE PRY2205_ROL_P';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1921 THEN RAISE; END IF;
END;
/

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE INDEX,
      CREATE SEQUENCE, CREATE SYNONYM, CREATE PUBLIC SYNONYM
TO PRY2205_ROL_D;

GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE,
      CREATE TRIGGER, CREATE VIEW
TO PRY2205_ROL_P;

GRANT PRY2205_ROL_D TO PRY2205_USER1;
GRANT PRY2205_ROL_P TO PRY2205_USER2;

CREATE OR REPLACE PUBLIC SYNONYM PRESTAMO     FOR PRY2205_USER1.PRESTAMO;
CREATE OR REPLACE PUBLIC SYNONYM LIBRO        FOR PRY2205_USER1.LIBRO;
CREATE OR REPLACE PUBLIC SYNONYM EJEMPLAR     FOR PRY2205_USER1.EJEMPLAR;
CREATE OR REPLACE PUBLIC SYNONYM ALUMNO       FOR PRY2205_USER1.ALUMNO;
CREATE OR REPLACE PUBLIC SYNONYM CARRERA      FOR PRY2205_USER1.CARRERA;
CREATE OR REPLACE PUBLIC SYNONYM REBAJA_MULTA FOR PRY2205_USER1.REBAJA_MULTA;

GRANT SELECT ON PRY2205_USER1.PRESTAMO     TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.LIBRO        TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.EJEMPLAR     TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.ALUMNO       TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.CARRERA      TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.REBAJA_MULTA TO PRY2205_ROL_P;

--------------------------------------------------------------------------------
-- BLOQUE 2: USUARIO PRY2205_USER2
--------------------------------------------------------------------------------

BEGIN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_CONTROL_STOCK START WITH 1 INCREMENT BY 1';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -955 THEN RAISE; END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE CONTROL_STOCK_LIBROS PURGE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE CONTROL_STOCK_LIBROS AS
SELECT
    l.libroid AS ID_LIBRO,
    l.nombre_libro,
    (SELECT COUNT(*) FROM EJEMPLAR e WHERE e.libroid = l.libroid) AS TOTAL_EJEMPLARES,
    COUNT(p.prestamoid) AS EJEMPLARES_EN_PRESTAMO,
    (SELECT COUNT(*) FROM EJEMPLAR e WHERE e.libroid = l.libroid)
        - COUNT(p.prestamoid) AS EJEMPLARES_DISPONIBLES,
    ROUND(
        (COUNT(p.prestamoid) /
        (SELECT COUNT(*) FROM EJEMPLAR e WHERE e.libroid = l.libroid)) * 100
    ) AS PORC_PRESTAMO,
    CASE
        WHEN ((SELECT COUNT(*) FROM EJEMPLAR e WHERE e.libroid = l.libroid)
              - COUNT(p.prestamoid)) > 2
        THEN 'S'
        ELSE 'N'
    END AS IND_STOCK_CRITICO
FROM LIBRO l
JOIN PRESTAMO p
    ON l.libroid = p.libroid
WHERE EXTRACT(YEAR FROM p.fecha_inicio) = EXTRACT(YEAR FROM SYSDATE) - 2
  AND p.empleadoid IN (150, 180, 190)
GROUP BY l.libroid, l.nombre_libro;

ALTER TABLE CONTROL_STOCK_LIBROS ADD ID_CONTROL NUMBER;

UPDATE CONTROL_STOCK_LIBROS
SET ID_CONTROL = SEQ_CONTROL_STOCK.NEXTVAL;

COMMIT;

--------------------------------------------------------------------------------
-- BLOQUE 3: USUARIO PRY2205_USER1
--------------------------------------------------------------------------------

CREATE OR REPLACE VIEW VW_DETALLE_MULTAS AS
SELECT
    p.prestamoid AS ID_PRESTAMO,
    INITCAP(a.nombre || ' ' || a.apaterno || ' ' || a.amaterno) AS NOMBRE_ALUMNO,
    c.descripcion AS NOMBRE_CARRERA,
    l.libroid AS ID_LIBRO,
    TO_CHAR(l.precio, '$999G999') AS PRECIO_LIBRO,
    p.fecha_termino,
    p.fecha_entrega,
    (p.fecha_entrega - p.fecha_termino) AS DIAS_ATRASO,
    TO_CHAR(
        ROUND(l.precio * 0.03 * (p.fecha_entrega - p.fecha_termino)),
        '$999G999'
    ) AS VALOR_MULTA,
    TO_CHAR(
        ROUND(
            (l.precio * 0.03 * (p.fecha_entrega - p.fecha_termino)) -
            ((l.precio * 0.03 * (p.fecha_entrega - p.fecha_termino))
             * NVL(rm.porc_rebaja_multa, 0) / 100)
        ),
        '$999G999'
    ) AS MULTA_FINAL
FROM PRESTAMO p
JOIN ALUMNO a   ON p.alumnoid = a.alumnoid
JOIN CARRERA c  ON a.carreraid = c.carreraid
JOIN EJEMPLAR e ON p.ejemplarid = e.ejemplarid
JOIN LIBRO l    ON e.libroid = l.libroid
LEFT JOIN REBAJA_MULTA rm ON c.carreraid = rm.carreraid
WHERE p.fecha_entrega > p.fecha_termino
  AND EXTRACT(YEAR FROM p.fecha_termino) = EXTRACT(YEAR FROM SYSDATE) - 2
ORDER BY p.fecha_entrega DESC;

BEGIN
    EXECUTE IMMEDIATE 'CREATE INDEX IDX_PRESTAMO_FECHAS ON PRESTAMO(fecha_termino, fecha_entrega)';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -955 THEN RAISE; END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'CREATE INDEX IDX_PRESTAMO_ALUMNO ON PRESTAMO(alumnoid)';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -955 THEN RAISE; END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'CREATE INDEX IDX_ALUMNO_CARRERA ON ALUMNO(carreraid)';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -955 THEN RAISE; END IF;
END;
/
