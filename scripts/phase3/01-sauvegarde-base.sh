#!/usr/bin/env bash
# 01-sauvegarde-base.sh  (srv2)
# Sauvegarde complète de la base helpdesk avant une mise à jour.
#
# Usage : sudo ./01-sauvegarde-base.sh <nom>     ex : avant-v2

set -euo pipefail

NOM="${1:-}"
DIR="/var/lib/pgsql/backups"
FICHIER="$DIR/helpdesk-${NOM}.dump"

[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }
[[ -n "$NOM" ]] || { echo "Usage : sudo $0 <nom>   ex : avant-v2"; exit 1; }
[[ ! -e "$FICHIER" ]] || { echo "Erreur : $FICHIER existe déjà"; exit 1; }

install -d -o postgres -g postgres -m 700 "$DIR"

echo "== pg_dump (format custom)"
sudo -u postgres pg_dump -Fc -d helpdesk -f "$FICHIER"
chmod 600 "$FICHIER"

echo "== Vérification : la sauvegarde est lisible"
sudo -u postgres pg_restore -l "$FICHIER" | grep -E 'TABLE|SEQUENCE'
ls -l "$FICHIER"
sha256sum "$FICHIER"

echo "== État de la base au moment de la sauvegarde"
sudo -u postgres psql -d helpdesk -c '\dt'
sudo -u postgres psql -d helpdesk -c 'SELECT count(*) AS tickets FROM tickets;'
