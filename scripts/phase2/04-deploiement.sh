#!/usr/bin/env bash
# 04-deploiement.sh  (srv1)
# Vérifie l'empreinte d'un WAR HelpDesk, l'archive dans /opt/releases/helpdesk
# puis le déploie sous le nom helpdesk.war (contexte /helpdesk).
#
# Usage : sudo ./04-deploiement.sh /tmp/helpdesk-v1.war <sha256 attendu>

set -euo pipefail

WAR="${1:-}"
SHA_ATTENDU="${2:-}"
CATALINA="/opt/tomcat/current"
RELEASES="/opt/releases/helpdesk"

[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }
[[ -f "$WAR" && -n "$SHA_ATTENDU" ]] || { echo "Usage : sudo $0 fichier.war sha256"; exit 1; }

echo "== Contrôle de l'empreinte"
echo "$SHA_ATTENDU  $WAR" | sha256sum -c -

echo "== Archivage dans $RELEASES"
install -d -o root -g root -m 0755 "$RELEASES"
install -o root -g root -m 0644 "$WAR" "$RELEASES/$(basename "$WAR")"

echo "== Déploiement"
install -o tomcat -g tomcat -m 0640 "$RELEASES/$(basename "$WAR")" "$CATALINA/webapps/helpdesk.war"
sleep 15

echo "== Tests"
curl -fsS http://127.0.0.1:8080/helpdesk/health; echo
curl -fsS -o /dev/null -w 'tickets : HTTP %{http_code}\n' http://127.0.0.1:8080/helpdesk/tickets
