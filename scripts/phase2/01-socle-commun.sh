#!/usr/bin/env bash
# 01-socle-commun.sh
# Prépare une VM du socle A : nom d'hôte, /etc/hosts, mises à jour, heure.
# Sur srv3, crée aussi le compte et les dossiers de sauvegarde.
#
# Usage : sudo ./01-socle-commun.sh <srv1|srv2|srv3> [--no-update]

set -euo pipefail

DOMAINE="helpdesk.lab"

usage() {
  echo "Usage : sudo $0 srv1|srv2|srv3 [--no-update]"
  exit 1
}

[[ $# -ge 1 ]] || usage
[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }

NOM="$1"
MAJ="oui"
[[ "${2:-}" == "--no-update" ]] && MAJ="non"
[[ "$NOM" =~ ^srv[123]$ ]] || usage

configurer_hostname() {
  echo "== Nom d'hôte : ${NOM}.${DOMAINE}"
  hostnamectl set-hostname "${NOM}.${DOMAINE}"
}

ajouter_hote() {
  # ajoute la ligne seulement si l'IP n'est pas déjà dans /etc/hosts
  local ip="$1"; shift
  if grep -qE "^${ip//./\\.}[[:space:]]" /etc/hosts; then
    echo "-> $ip déjà présent dans /etc/hosts"
  else
    echo "$ip  $*" >> /etc/hosts
    echo "-> ajout : $ip  $*"
  fi
}

configurer_hosts() {
  echo "== /etc/hosts"
  [[ -f /etc/hosts.bak ]] || cp -a /etc/hosts /etc/hosts.bak
  ajouter_hote 192.168.118.128 "srv1.${DOMAINE}  srv1"
  ajouter_hote 192.168.118.129 "srv2.${DOMAINE}  srv2  db-host"
  ajouter_hote 192.168.118.130 "srv3.${DOMAINE}  srv3  backup-host"
}

mettre_a_jour() {
  if [[ "$MAJ" == "oui" ]]; then
    echo "== Mise à jour des paquets"
    dnf update -y
  else
    echo "== Mise à jour ignorée (--no-update)"
  fi
}

verifier_heure() {
  echo "== Heure"
  timedatectl set-timezone Europe/Paris
  systemctl enable --now chronyd
  timedatectl | grep -E 'Time zone|synchronized'
}

preparer_sauvegardes() {
  # uniquement sur srv3
  echo "== Compte et dossiers de sauvegarde"
  if ! id hdbackup &>/dev/null; then
    useradd --system --home-dir /srv/backups --create-home --shell /bin/bash hdbackup
    passwd -l hdbackup
  else
    echo "-> compte hdbackup déjà présent"
  fi
  mkdir -p /srv/backups/helpdesk/{db,app,config}
  chown -R hdbackup:hdbackup /srv/backups
  chmod -R 750 /srv/backups
  id hdbackup
}

verifier() {
  echo "== Vérification"
  echo "hostname : $(hostname -f)"
  getent hosts srv1 db-host backup-host
}

configurer_hostname
configurer_hosts
mettre_a_jour
verifier_heure
[[ "$NOM" == "srv3" ]] && preparer_sauvegardes
verifier
echo "== Terminé pour ${NOM}"
