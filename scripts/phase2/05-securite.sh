#!/usr/bin/env bash
# 05-securite.sh  (srv1, srv2 ou srv3)
# Pare-feu selon la matrice des flux, SSH sans root, manager Tomcat en local seulement.
#
# Usage : sudo ./05-securite.sh srv1|srv2|srv3
#
# ATTENTION : garder une session SSH ouverte pendant l'exécution et tester
# une nouvelle connexion avant de la fermer.

set -euo pipefail

ROLE="${1:-}"
PC="192.168.118.1"
SRV1="192.168.118.128"
SRV2="192.168.118.129"
LAN="192.168.118.0/24"

[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }
[[ "$ROLE" =~ ^srv[123]$ ]] || { echo "Usage : sudo $0 srv1|srv2|srv3"; exit 1; }

fw() { firewall-cmd --permanent "$@" >/dev/null 2>&1 || true; }
ssh_depuis() { fw --add-rich-rule="rule family=\"ipv4\" source address=\"$1/32\" service name=\"ssh\" accept"; }

pare_feu() {
  echo "== Pare-feu ($ROLE)"
  # 1. on ajoute d'abord ce qui est autorisé
  ssh_depuis "$PC"                                                  # F3
  case "$ROLE" in
    srv1) fw --add-rich-rule="rule family=\"ipv4\" source address=\"$LAN\" port port=\"8080\" protocol=\"tcp\" accept" ;;  # F1
    srv2) fw --add-rich-rule="rule family=\"ipv4\" source address=\"$SRV1/32\" port port=\"5432\" protocol=\"tcp\" accept" ;; # F2
    srv3) ssh_depuis "$SRV1"; ssh_depuis "$SRV2" ;;                 # F5, F4
  esac
  # 2. puis on retire ce qui reste des TP
  for s in ssh http cockpit; do fw --remove-service="$s"; done
  for p in 21/tcp 40000-40100/tcp 8080/tcp 8180/tcp 9990/tcp; do fw --remove-port="$p"; done
  if [[ "$ROLE" != srv2 ]]; then
    for port in 5432 3306; do
      fw --remove-rich-rule="rule family=\"ipv4\" source address=\"$SRV2/32\" port port=\"$port\" protocol=\"tcp\" accept"
    done
  fi
  firewall-cmd --reload
  firewall-cmd --list-all
}

ssh_durci() {
  echo "== SSH"
  id -nG sarah | grep -qw wheel || { echo "Erreur : sarah n'est pas dans wheel, on arrête"; exit 1; }
  local users="sarah"
  [[ "$ROLE" == srv3 ]] && users="sarah hdbackup"
  printf 'PermitRootLogin no\nAllowUsers %s\n' "$users" > /etc/ssh/sshd_config.d/10-helpdesk.conf
  # fichier créé par l'installateur Rocky, lu avant le nôtre (PermitRootLogin yes)
  if [[ -f /etc/ssh/sshd_config.d/01-permitrootlogin.conf ]]; then
    mv /etc/ssh/sshd_config.d/01-permitrootlogin.conf /root/01-permitrootlogin.conf.bak
  fi
  sshd -t
  systemctl reload sshd
  sshd -T | grep -E 'permitrootlogin|allowusers'
}

tomcat_admin() {
  echo "== Tomcat : manager en local, applis d'exemple retirées"
  local ctx=/opt/tomcat/current/webapps/manager/META-INF/context.xml
  sed -i "s|,$PC/32||" "$ctx"
  grep 'allow=' "$ctx"
  rm -rf /opt/tomcat/current/webapps/examples /opt/tomcat/current/webapps/docs
  ss -ltn | grep -E ':8005|:8080'
}

pare_feu
ssh_durci
[[ "$ROLE" == srv1 ]] && tomcat_admin
echo "Terminé. Tester une nouvelle connexion SSH avant de fermer la session."
