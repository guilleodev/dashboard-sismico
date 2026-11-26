-- Crea un usuario con permisos reales de solo lectura para el dashboard.
-- Ejecutar como superusuario sobre la BD "observatorio" (ver README, apartado "Usuario de solo lectura").
-- Sustituir <CONTRASEÑA> antes de ejecutar y NO subir el valor real a ningún repositorio.

CREATE ROLE dashboard_ro LOGIN PASSWORD '<CONTRASEÑA>';

GRANT CONNECT ON DATABASE observatorio TO dashboard_ro;
GRANT USAGE ON SCHEMA historico, live, geo TO dashboard_ro;
GRANT SELECT ON historico.evento, live.evento_actual, geo.pais TO dashboard_ro;
