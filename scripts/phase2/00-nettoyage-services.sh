#!/usr/bin/env bash
# 00-nettoyage-services.sh
# Désactive les services hérités des TP qui ne correspondent pas au rôle de la VM.
# On ne désinstalle rien : les services sont seulement arrêtés et désactivés.
#
# Usage : sudo ./00-nettoyage-services.sh <role>
#   role = middleware (srv1) | database (srv2) | backup (srv3)

set -euo pipefail

usage() {
  echo "Usage : sudo $0 middleware|database|backup"
  exit 1
}

[[ $# -eq 1 ]] || usage
[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }

ROLE="$1"
case "$ROLE" in
  middleware) A_DESACTIVER="wildfly mysqld postgresql httpd" ;;   # srv1 : on garde tomcat
  database)   A_DESACTIVER="wildfly mysqld tomcat httpd" ;;       # srv2 : on garde postgresql
  backup)     A_DESACTIVER="wildfly mysqld postgresql tomcat httpd" ;;
  *) usage ;;
esac

echo "== Rôle : $ROLE"
for svc in $A_DESACTIVER; do
  if systemctl list-unit-files "${svc}.service" --no-legend | grep -q "$svc"; then
    echo "-> désactivation de $svc"
    systemctl disable --now "$svc" || true
  else
    echo "-> $svc absent, rien à faire"
  fi
done

echo "== Services encore actifs :"
systemctl list-units --type=service --state=running \
  | grep -Ei 'tomcat|wildfly|postgres|mysql|httpd' || echo "(aucun)"

echo "== Ports en écoute :"
ss -lntp | grep -E ':(8080|8180|8443|9990|5432|3306)\b' || echo "(aucun port applicatif)"

echo "== Mémoire :"
free -h | head -2
