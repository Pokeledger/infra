#!/usr/bin/env bash
# Exécuté une seule fois, à la première création du volume Postgres.
set -euo pipefail

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<SQL
-- Rôles : un par service
CREATE ROLE auth_svc          LOGIN PASSWORD '${AUTH_DB_PASSWORD}';
CREATE ROLE core_svc          LOGIN PASSWORD '${CORE_DB_PASSWORD}';
CREATE ROLE catalog_sync_svc  LOGIN PASSWORD '${CATALOG_SYNC_DB_PASSWORD}';
CREATE ROLE import_export_svc LOGIN PASSWORD '${IMPORT_EXPORT_DB_PASSWORD}';

-- Schémas : auth appartient à Auth, le reste à Core (propriétaire des migrations)
CREATE SCHEMA auth       AUTHORIZATION auth_svc;
CREATE SCHEMA catalog    AUTHORIZATION core_svc;
CREATE SCHEMA collection AUTHORIZATION core_svc;
CREATE SCHEMA goals      AUTHORIZATION core_svc;
CREATE SCHEMA history    AUTHORIZATION core_svc;

-- Personne d'autre que Auth n'accède à auth.*
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON SCHEMA auth FROM PUBLIC;

-- catalog-sync : lit/écrit catalog
GRANT USAGE ON SCHEMA catalog TO catalog_sync_svc;
ALTER DEFAULT PRIVILEGES FOR ROLE core_svc IN SCHEMA catalog
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO catalog_sync_svc;
ALTER DEFAULT PRIVILEGES FOR ROLE core_svc IN SCHEMA catalog
  GRANT USAGE, SELECT ON SEQUENCES TO catalog_sync_svc;

-- import-export : lit catalog, lit/écrit collection et history
GRANT USAGE ON SCHEMA catalog, collection, history TO import_export_svc;
ALTER DEFAULT PRIVILEGES FOR ROLE core_svc IN SCHEMA catalog
  GRANT SELECT ON TABLES TO import_export_svc;
ALTER DEFAULT PRIVILEGES FOR ROLE core_svc IN SCHEMA collection, history
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO import_export_svc;
ALTER DEFAULT PRIVILEGES FOR ROLE core_svc IN SCHEMA collection, history
  GRANT USAGE, SELECT ON SEQUENCES TO import_export_svc;
SQL
