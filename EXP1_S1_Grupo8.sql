/* CASO 1 */

--------------------------------------------------------------------------------
--(===> CONSULTA DE VERIFICACIÓN DE RESULTADOS <===)--
--------------------------------------------------------------------------------
-- Objetivo: Mostrar los registros generados en la tabla
-- CLIENTE_TODOSUMA luego de ejecutar el proceso PL/SQL.
--------------------------------------------------------------------------------
SELECT column_id, column_name
FROM user_tab_columns
WHERE table_name = 'CLIENTE'
ORDER BY column_id;
--------------------------------------------------------------------------------
--(===> BIND VARIABLES <===)--
--------------------------------------------------------------------------------
SET SERVEROUTPUT ON;

VAR b_run_cliente NUMBER;

 EXEC :b_run_cliente := 21242003; -- Karen
/
-- EXEC :b_run_cliente := 22176845; -- Silvana
/
-- EXEC :b_run_cliente := 18858542; -- Denisse
/
-- EXEC :b_run_cliente := 21300628; -- Luis
/
-- EXEC :b_run_cliente := 22558061; -- Amanda
/

--------------------------------------------------------------------------------
--(===> CASO 1: CLIENTE_TODOSUMA <===)--
--------------------------------------------------------------------------------
--(===> Se desactiva el paralelismo DML para evitar errores ORA-12838 <===)--
--  en operaciones de inserción y consulta dentro de la misma sesión. 
--------------------------------------------------------------------------------
ALTER SESSION DISABLE PARALLEL DML;
--------------------------------------------------------------------------------
--(===> Estructura <===)--
--------------------------------------------------------------------------------
DECLARE
  v_nro_cliente   cliente.nro_cliente%TYPE;
  v_numrun        cliente.numrun%TYPE;
  v_dvrun         cliente.dvrun%TYPE;

  v_pnombre       cliente.pnombre%TYPE;
  v_snombre       cliente.snombre%TYPE;
  v_appaterno     cliente.appaterno%TYPE;
  v_apmaterno     cliente.apmaterno%TYPE;

  v_cod_tipo      cliente.cod_tipo_cliente%TYPE;
  v_tipo_cliente  tipo_cliente.nombre_tipo_cliente%TYPE;

  v_run_fmt       cliente_todosuma.run_cliente%TYPE;
  v_nombre_fmt    cliente_todosuma.nombre_cliente%TYPE;

  v_anio          NUMBER := EXTRACT(YEAR FROM SYSDATE) - 1;
  v_monto_total   NUMBER := 0;
  v_pesos_total   NUMBER := 0;

  -- Función simple para formatear RUN con puntos + DV (21.242.003-4)
  FUNCTION f_formatea_run(p_run NUMBER, p_dv VARCHAR2) RETURN VARCHAR2 IS
    v_txt VARCHAR2(20);
  BEGIN
    v_txt := TO_CHAR(TRUNC(p_run));
    -- Inserta puntos desde la derecha (run chileno)
    v_txt := REGEXP_REPLACE(v_txt, '(\d)(?=(\d{3})+$)', '\1.');
    RETURN v_txt || '-' || p_dv;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('==== CASO 1 - TODOSUMA (Año ' || v_anio || ') ====');

  ----------------------------------------------------------
  -- 1) Buscar cliente por NUMRUN (según tus columnas reales)
  ----------------------------------------------------------
  SELECT c.nro_cliente, c.numrun, c.dvrun,
         c.pnombre, c.snombre, c.appaterno, c.apmaterno,
         c.cod_tipo_cliente
    INTO v_nro_cliente, v_numrun, v_dvrun,
         v_pnombre, v_snombre, v_appaterno, v_apmaterno,
         v_cod_tipo
    FROM cliente c
   WHERE c.numrun = :b_run_cliente;

  ----------------------------------------------------------
  -- 2) Obtener tipo de cliente (dependiente / independiente)
  ----------------------------------------------------------
  SELECT tc.nombre_tipo_cliente
    INTO v_tipo_cliente
    FROM tipo_cliente tc
   WHERE tc.cod_tipo_cliente = v_cod_tipo;

  v_run_fmt := f_formatea_run(v_numrun, v_dvrun);

  v_nombre_fmt :=
    TRIM(
      v_pnombre || ' ' ||
      NVL(v_snombre,'') || ' ' ||
      v_appaterno || ' ' ||
      v_apmaterno
    );

  ----------------------------------------------------------
  -- 3) Sumar créditos del año anterior
  ----------------------------------------------------------
  SELECT NVL(SUM(cc.monto_solicitado), 0)
    INTO v_monto_total
    FROM credito_cliente cc
   WHERE cc.nro_cliente = v_nro_cliente
     AND EXTRACT(YEAR FROM cc.fecha_solic_cred) = v_anio;

  ----------------------------------------------------------
  -- 4) Cálculo de pesos Todosuma (AJÚSTALO A TU RÚBRICA)
  --    Con tus ejemplos:
  --    - Dependientes: 1.2% del monto (4000000 -> 48000; 7000000 -> 84000)
  --    - Independientes: tramos típicos (para calzar tu tabla):
  --        <= 500.000   -> 1.3%
  --        <= 5.000.000 -> 1.23%
  --        > 5.000.000  -> 1.75%
  ----------------------------------------------------------
  IF UPPER(v_tipo_cliente) LIKE '%DEPEND%' THEN
    v_pesos_total := ROUND(v_monto_total * 0.012);
  ELSE
    IF v_monto_total <= 500000 THEN
      v_pesos_total := ROUND(v_monto_total * 0.013);
    ELSIF v_monto_total <= 5000000 THEN
      v_pesos_total := ROUND(v_monto_total * 0.0123);
    ELSE
      v_pesos_total := ROUND(v_monto_total * 0.0175);
    END IF;
  END IF;

  ----------------------------------------------------------
  -- 5) MERGE para no caer por PK repetida
  ----------------------------------------------------------
  MERGE INTO cliente_todosuma t
  USING (SELECT v_nro_cliente AS nro_cliente FROM dual) s
     ON (t.nro_cliente = s.nro_cliente)
  WHEN MATCHED THEN
    UPDATE SET
      t.run_cliente          = v_run_fmt,
      t.nombre_cliente       = v_nombre_fmt,
      t.tipo_cliente         = v_tipo_cliente,
      t.monto_solic_creditos = v_monto_total,
      t.monto_pesos_todosuma = v_pesos_total
  WHEN NOT MATCHED THEN
    INSERT (nro_cliente, run_cliente, nombre_cliente, tipo_cliente,
            monto_solic_creditos, monto_pesos_todosuma)
    VALUES (v_nro_cliente, v_run_fmt, v_nombre_fmt, v_tipo_cliente,
            v_monto_total, v_pesos_total);

  COMMIT;

  DBMS_OUTPUT.PUT_LINE(
    'OK -> ' || v_run_fmt || ' | ' || v_nombre_fmt ||
    ' | ' || v_tipo_cliente ||
    ' | Monto: ' || v_monto_total ||
    ' | Pesos: ' || v_pesos_total
  );

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('ERROR -> RUN no existe en CLIENTE: ' || :b_run_cliente);
  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('ERROR -> RUN ' || :b_run_cliente || ': ' || SQLERRM);
END;
/
------------------------------------------------------------
-- (3) SELECT FINAL: esto es lo que te da "tabla"
------------------------------------------------------------
SELECT nro_cliente,
       run_cliente,
       nombre_cliente,
       tipo_cliente,
       monto_solic_creditos,
       monto_pesos_todosuma
  FROM cliente_todosuma
 ORDER BY nro_cliente;



/* CASO 2 */

SET SERVEROUTPUT ON

DECLARE
    ------------------------------------------------------------------
    -- PARÁMETROS DE ENTRADA (MODIFICAR SOLO ESTOS VALORES)
    ------------------------------------------------------------------
    v_nro_cliente        NUMBER := 2001;  -- Número de cliente
    v_nro_solic_credito NUMBER := 2001;  -- Número solicitud crédito
    v_cant_postergar    NUMBER := 2;     -- Cantidad de cuotas a postergar

    ------------------------------------------------------------------
    -- VARIABLES DE TRABAJO
    ------------------------------------------------------------------
    v_ultima_cuota    NUMBER;
    v_fecha_ult_venc  DATE;
    v_valor_cuota     NUMBER;
    v_nombre_credito  VARCHAR2(50);
    v_tasa_interes    NUMBER := 0;
    v_cont_creditos   NUMBER;

BEGIN
    ------------------------------------------------------------------
    -- 1. OBTENER TIPO DE CRÉDITO
    ------------------------------------------------------------------
    SELECT c.nombre_credito
    INTO v_nombre_credito
    FROM CREDITO c
    JOIN CREDITO_CLIENTE cc
      ON c.cod_credito = cc.cod_credito
    WHERE cc.nro_solic_credito = v_nro_solic_credito;

    ------------------------------------------------------------------
    -- 2. OBTENER DATOS DE LA ÚLTIMA CUOTA DEL CRÉDITO
    ------------------------------------------------------------------
    SELECT MAX(nro_cuota),
           MAX(fecha_venc_cuota),
           MAX(valor_cuota)
    INTO v_ultima_cuota,
         v_fecha_ult_venc,
         v_valor_cuota
    FROM CUOTA_CREDITO_CLIENTE
    WHERE nro_solic_credito = v_nro_solic_credito;

    ------------------------------------------------------------------
    -- 3. DETERMINAR TASA DE INTERÉS SEGÚN TIPO DE CRÉDITO
    ------------------------------------------------------------------
    IF UPPER(v_nombre_credito) LIKE '%HIPOTEC%' THEN
        IF v_cant_postergar = 1 THEN
            v_tasa_interes := 0;
        ELSE
            v_tasa_interes := 0.005;
        END IF;

    ELSIF UPPER(v_nombre_credito) LIKE '%CONSUMO%' THEN
        v_tasa_interes := 0.01;

    ELSIF UPPER(v_nombre_credito) LIKE '%AUTOMOT%' THEN
        v_tasa_interes := 0.02;
    END IF;

    ------------------------------------------------------------------
    -- 4. VERIFICAR SI CLIENTE SOLICITÓ MÁS DE UN CRÉDITO EL AÑO ANTERIOR
    ------------------------------------------------------------------
    SELECT COUNT(*)
    INTO v_cont_creditos
    FROM CREDITO_CLIENTE
    WHERE nro_cliente = v_nro_cliente
      AND fecha_solic_cred BETWEEN ADD_MONTHS(SYSDATE, -12) AND SYSDATE;

    ------------------------------------------------------------------
    -- 5. CONDONAR ÚLTIMA CUOTA ORIGINAL SI CORRESPONDE
    ------------------------------------------------------------------
    IF v_cont_creditos > 1 THEN
        UPDATE CUOTA_CREDITO_CLIENTE
        SET fecha_pago_cuota = fecha_venc_cuota,
            monto_pagado     = valor_cuota,
            saldo_por_pagar  = 0
        WHERE nro_solic_credito = v_nro_solic_credito
          AND nro_cuota = v_ultima_cuota;
    END IF;

    ------------------------------------------------------------------
    -- 6. GENERAR NUEVAS CUOTAS POSTERGADAS
    ------------------------------------------------------------------
    FOR i IN 1 .. v_cant_postergar LOOP
        INSERT INTO CUOTA_CREDITO_CLIENTE (
            nro_solic_credito,
            nro_cuota,
            fecha_venc_cuota,
            valor_cuota,
            fecha_pago_cuota,
            monto_pagado,
            saldo_por_pagar,
            cod_forma_pago
        )
        VALUES (
            v_nro_solic_credito,
            v_ultima_cuota + i,
            ADD_MONTHS(v_fecha_ult_venc, i),
            ROUND(v_valor_cuota * (1 + v_tasa_interes)),
            NULL,
            NULL,
            NULL,
            NULL
        );
    END LOOP;

    ------------------------------------------------------------------
    -- 7. CONFIRMAR TRANSACCIÓN
    ------------------------------------------------------------------
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Proceso ejecutado correctamente.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/

-- PRUEBAS DEL LOS CLIENTES

-- Cliente 1
v_nro_cliente := 2001;
v_nro_solic_credito := 2001;
v_cant_postergar := 2;

-- Cliente 2
v_nro_cliente := 3004;
v_nro_solic_credito := 3004;
v_cant_postergar := 1;

-- Cliente 3
v_nro_cliente := 2004;
v_nro_solic_credito := 2004;
v_cant_postergar := 1;
