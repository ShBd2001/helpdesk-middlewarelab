#!/usr/bin/env bash
# 02-migration-v2.sh  (srv2)
# Passe le schéma de la base helpdesk en V2 : colonne assigned_team et table ticket_history.
# Chaque script est exécuté dans une seule transaction (-1) : en cas d'erreur, rien n'est appliqué.
# Lancer 01-sauvegarde-base.sh avant.
#
# Usage : sudo ./02-migration-v2.sh /chemin/vers/dossier-sql

set -euo pipefail

SQL_DIR="${1:-}"

[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }
[[ -f "$SQL_DIR/V2__evolution.sql" && -f "$SQL_DIR/V2__permissions.sql" ]] \
  || { echo "Usage : sudo $0 /chemin/vers/dossier-sql"; exit 1; }

deja_v2=$(sudo -u postgres psql -qAt -d helpdesk -c \
  "SELECT 1 FROM information_schema.columns WHERE table_name='tickets' AND column_name='assigned_team'")
if [[ -n "$deja_v2" ]]; then
  echo "-> la base est déjà en V2, rien à faire"
else
  echo "== V2__evolution.sql"
  sudo -u postgres psql -v ON_ERROR_STOP=1 -1 -d helpdesk -f "$SQL_DIR/V2__evolution.sql"
  echo "== V2__permissions.sql"
  sudo -u postgres psql -v ON_ERROR_STOP=1 -1 -d helpdesk -f "$SQL_DIR/V2__permissions.sql"
fi

echo "== Vérifications"
sudo -u postgres psql -d helpdesk -c '\dt'
sudo -u postgres psql -d helpdesk -c '\dp ticket_history'
sudo -u postgres psql -d helpdesk -c 'SELECT id, title, assigned_team FROM tickets ORDER BY id;'
