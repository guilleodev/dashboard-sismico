-- Usuario de solo lectura para el servidor de AWS (compose.aws.yaml).
-- Solo existen los esquemas historico y geo, por eso no se da acceso a live.
-- La contraseña se pasa como variable de psql para que no quede escrita en ningún archivo:
--   RO_PW=$(openssl rand -hex 24)
--   docker compose -f compose.aws.yaml exec -T -e RO_PW="$RO_PW" postgres \
--     sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -v pw="$RO_PW"' \
--     < sql/02_usuario_solo_lectura_aws.sql
-- Después hay que guardar DASHBOARD_RO_USER=dashboard_ro y DASHBOARD_RO_PASSWORD en el .env del servidor.

CREATE ROLE dashboard_ro LOGIN PASSWORD :'pw';
ALTER ROLE dashboard_ro SET default_transaction_read_only = on;

GRANT CONNECT ON DATABASE observatorio TO dashboard_ro;
GRANT USAGE ON SCHEMA historico, geo TO dashboard_ro;
GRANT SELECT ON historico.evento, geo.pais TO dashboard_ro;
