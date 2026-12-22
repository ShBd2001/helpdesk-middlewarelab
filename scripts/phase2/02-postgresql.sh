#!/usr/bin/env bash
# 02-postgresql.sh  (srv2)
# Installe et configure PostgreSQL 16, crée le rôle helpdesk_app, la base helpdesk
# et le schéma V1. Relançable : chaque étape vérifie ce qui existe déjà.
#
# Usage : sudo ./02-postgresql.sh /chemin/vers/dossier-sql
#   le dossier doit contenir V1__schema.sql et V1__permissions.sql
#
# Remarque : provision_account_database.sql (fourni) utilise "\prompt -s", option
# non reconnue par psql 16. Le rôle et la base sont donc créés ici, et le mot de passe
# est saisi avec \password (saisie masquée, mot de passe envoyé déjà chiffré).

set -euo pipefail

SQL_DIR="${1:-}"
PGDATA="/var/lib/pgsql/data"
IP_DB="192.168.118.129"
IP_MW="192.168.118.128"

[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }
[[ -f "$SQL_DIR/V1__schema.sql" && -f "$SQL_DIR/V1__permissions.sql" ]] \
  || { echo "Usage : sudo $0 /chemin/vers/dossier-sql"; exit 1; }

psql_pg() { sudo -u postgres psql -v ON_ERROR_STOP=1 -qAt "$@"; }

installer() {
  echo "== Installation de PostgreSQL 16"
  dnf module enable -y postgresql:16
  dnf install -y postgresql-server postgresql-contrib
  if [[ ! -f "$PGDATA/PG_VERSION" ]]; then
    postgresql-setup --initdb
  else
    echo "-> cluster déjà initialisé"
  fi
  systemctl enable --now postgresql
  psql --version
}

configurer() {
  echo "== Écoute et journalisation"
  psql_pg -c "ALTER SYSTEM SET listen_addresses = 'localhost,${IP_DB}';"
  psql_pg -c "ALTER SYSTEM SET password_encryption = 'scram-sha-256';"
  psql_pg -c "ALTER SYSTEM SET log_connections = on;"
  psql_pg -c "ALTER SYSTEM SET log_disconnections = on;"

  echo "== pg_hba.conf"
  [[ -f "$PGDATA/pg_hba.conf.orig" ]] || cp -a "$PGDATA/pg_hba.conf" "$PGDATA/pg_hba.conf.orig"
  cat > "$PGDATA/pg_hba.conf" <<HBA
# TYPE  DATABASE  USER          ADDRESS             METHOD
local   all       postgres                          peer
host    helpdesk  helpdesk_app  ${IP_MW}/32  scram-sha-256
host    all       all           0.0.0.0/0           reject
HBA
  chown postgres:postgres "$PGDATA/pg_hba.conf"
  chmod 600 "$PGDATA/pg_hba.conf"
  systemctl restart postgresql
}

creer_role_et_base() {
  echo "== Rôle helpdesk_app et base helpdesk"
  if [[ -z "$(psql_pg -c "SELECT 1 FROM pg_roles WHERE rolname='helpdesk_app'")" ]]; then
    psql_pg -c "CREATE ROLE helpdesk_app LOGIN;"
    echo "-> saisir le mot de passe de helpdesk_app (rien ne s'affiche) :"
    sudo -u postgres psql -c '\password helpdesk_app'
  else
    echo "-> rôle déjà présent (mot de passe inchangé)"
  fi
  if [[ -z "$(psql_pg -c "SELECT 1 FROM pg_database WHERE datname='helpdesk'")" ]]; then
    psql_pg -c "CREATE DATABASE helpdesk OWNER postgres;"
  else
    echo "-> base déjà présente"
  fi
  psql_pg -c "GRANT CONNECT ON DATABASE helpdesk TO helpdesk_app;"
  psql_pg -c "REVOKE CONNECT ON DATABASE helpdesk FROM PUBLIC;"
  psql_pg -c "ALTER ROLE helpdesk_app CONNECTION LIMIT 25;"
}

creer_schema_v1() {
  echo "== Schéma V1"
  if [[ -z "$(psql_pg -d helpdesk -c "SELECT 1 FROM pg_tables WHERE tablename='tickets'")" ]]; then
    sudo -u postgres psql -v ON_ERROR_STOP=1 -d helpdesk -f "$SQL_DIR/V1__schema.sql"
  else
    echo "-> table tickets déjà présente"
  fi
  sudo -u postgres psql -v ON_ERROR_STOP=1 -d helpdesk -f "$SQL_DIR/V1__permissions.sql"
}

ouvrir_pare_feu() {
  echo "== Pare-feu : 5432 pour srv1 uniquement"
  local regle="rule family=\"ipv4\" source address=\"${IP_MW}/32\" port port=\"5432\" protocol=\"tcp\" accept"
  if ! firewall-cmd --permanent --query-rich-rule="$regle" &>/dev/null; then
    firewall-cmd --permanent --add-rich-rule="$regle"
    firewall-cmd --reload
  else
    echo "-> règle déjà présente"
  fi
}

verifier() {
  echo "== Vérifications"
  systemctl is-active postgresql
  ss -lntp | grep 5432
  sudo -u postgres psql -c '\du helpdesk_app'
  sudo -u postgres psql -d helpdesk -c '\dt'
  sudo -u postgres psql -d helpdesk -c '\dp tickets'
  firewall-cmd --list-rich-rules
}

installer
configurer
creer_role_et_base
creer_schema_v1
ouvrir_pare_feu
verifier
echo "== Étape 2 terminée. Test à faire depuis srv1 :"
echo "   psql -h db-host -U helpdesk_app -d helpdesk -c 'SELECT current_user, inet_server_addr();'"
