#!/usr/bin/env bash
# 04-deploiement.sh  (srv1)
# Vérifie l'empreinte d'un WAR HelpDesk, l'archive dans /opt/releases/helpdesk
# puis le déploie sous le nom helpdesk.war (contexte /helpdesk).
# Sert pour la V1, la V2 et le retour arrière.
#
# Usage : sudo ./04-deploiement.sh /chemin/helpdesk-vX.war <sha256 attendu>
#
# Tomcat est arrêté pendant le déploiement et les dossiers webapps/helpdesk et
# work/.../helpdesk sont vidés : les JSP des WAR V1 et V2 ont la même date, et sans
# ce nettoyage Tomcat garde la page compilée de l'ancienne version.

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
if [[ "$(readlink -f "$WAR")" != "$RELEASES/$(basename "$WAR")" ]]; then
  install -o root -g root -m 0644 "$WAR" "$RELEASES/$(basename "$WAR")"
fi
ls -l "$RELEASES"

echo "== Déploiement"
systemctl stop tomcat
install -o tomcat -g tomcat -m 0640 "$RELEASES/$(basename "$WAR")" "$CATALINA/webapps/helpdesk.war"
rm -rf "$CATALINA/webapps/helpdesk" "$CATALINA/work/Catalina/localhost/helpdesk"
systemctl start tomcat
sleep 20

echo "== Tests"
curl -fsS http://127.0.0.1:8080/helpdesk/health; echo
curl -fsS http://127.0.0.1:8080/helpdesk/tickets | grep -o 'VERSION [0-9.]*'
