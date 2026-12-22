#!/usr/bin/env bash
# 03-tomcat.sh  (srv1)
# Prépare Tomcat 10.1 (déjà installé dans /opt/tomcat/current) pour HelpDesk :
# Java 21, secret hors Git, pilote PostgreSQL, ressource JNDI jdbc/HelpDeskDS.
# Relançable : chaque étape vérifie ce qui existe déjà.
#
# Usage : sudo ./03-tomcat.sh /chemin/vers/le/depot
#   (le dépôt fournit configuration/tomcat/helpdesk.xml)

set -euo pipefail

REPO="${1:-}"
CATALINA="/opt/tomcat/current"
UNIT="/etc/systemd/system/tomcat.service"
ENV_FILE="/etc/tomcat/helpdesk.env"
JAVA21="/usr/lib/jvm/jre-21-openjdk"
PGJDBC_VER="42.7.15"
PGJDBC_URL="https://repo1.maven.org/maven2/org/postgresql/postgresql/${PGJDBC_VER}/postgresql-${PGJDBC_VER}.jar"
PROP="org.apache.tomcat.util.digester.PROPERTY_SOURCE=org.apache.tomcat.util.digester.EnvironmentPropertySource"

[[ $EUID -eq 0 ]] || { echo "Erreur : lancer avec sudo"; exit 1; }
[[ -f "$REPO/configuration/tomcat/helpdesk.xml" ]] \
  || { echo "Usage : sudo $0 /chemin/vers/le/depot"; exit 1; }
[[ -x "$JAVA21/bin/java" ]] || { echo "Erreur : Java 21 absent ($JAVA21)"; exit 1; }

nettoyer() {
  echo "== 3.1 Arrêt de Tomcat et retrait des anciennes applis de test"
  systemctl stop tomcat || true
  rm -rf "$CATALINA/webapps/demoportal" "$CATALINA/webapps/demoportal.war"
  ls "$CATALINA/webapps"
}

secret() {
  echo "== 3.2 Fichier secret $ENV_FILE"
  install -d -o root -g root -m 0750 /etc/tomcat
  if [[ -s "$ENV_FILE" ]]; then
    echo "-> déjà présent, conservé (supprimer le fichier pour le refaire)"
  else
    read -rsp 'Mot de passe helpdesk_app : ' PW; echo
    [[ ${#PW} -ge 12 ]] || { echo "Erreur : 12 caractères minimum"; exit 1; }
    umask 077
    printf 'HELPDESK_DB_PASSWORD=%s\n' "$PW" > "$ENV_FILE"
    unset PW
  fi
  chown root:root "$ENV_FILE"; chmod 600 "$ENV_FILE"
  ls -l "$ENV_FILE"
}

service_java21() {
  echo "== 3.3 Service systemd : Java 21 + fichier secret"
  grep -q '^Environment=JAVA_HOME=' "$UNIT" \
    && sed -i "s|^Environment=JAVA_HOME=.*|Environment=JAVA_HOME=$JAVA21|" "$UNIT" \
    || sed -i "/^\[Service\]/a Environment=JAVA_HOME=$JAVA21" "$UNIT"
  grep -q "^EnvironmentFile=$ENV_FILE" "$UNIT" \
    || sed -i "/^Environment=JAVA_HOME=/a EnvironmentFile=$ENV_FILE" "$UNIT"
  systemctl daemon-reload
  grep -E 'JAVA_HOME|EnvironmentFile' "$UNIT"
}

pilote() {
  echo "== 3.4 Pilote pgJDBC $PGJDBC_VER"
  local jar="$CATALINA/lib/postgresql-${PGJDBC_VER}.jar"
  if [[ -f "$jar" ]]; then
    echo "-> déjà installé"
  else
    local tmp; tmp=$(mktemp -d)
    curl -fsSL -o "$tmp/p.jar" "$PGJDBC_URL"
    curl -fsSL -o "$tmp/p.sha1" "$PGJDBC_URL.sha1"
    echo "$(cat "$tmp/p.sha1")  $tmp/p.jar" | sha1sum -c -
    install -o root -g root -m 0644 "$tmp/p.jar" "$jar"
    rm -rf "$tmp"
  fi
  sha256sum "$jar"
}

jndi() {
  echo "== 3.5 Lecture des variables d'environnement par Tomcat"
  local cp="$CATALINA/conf/catalina.properties"
  if grep -qF "$PROP" "$cp"; then
    echo "-> déjà configuré"
  else
    cp -a "$cp" "$cp.bak"
    echo "$PROP" >> "$cp"
  fi

  echo "== 3.6 Ressource JNDI jdbc/HelpDeskDS"
  install -d -o tomcat -g tomcat -m 0750 "$CATALINA/conf/Catalina/localhost"
  install -o tomcat -g tomcat -m 0640 "$REPO/configuration/tomcat/helpdesk.xml" \
    "$CATALINA/conf/Catalina/localhost/helpdesk.xml"
  ls -l "$CATALINA/conf/Catalina/localhost/"
}

demarrer() {
  echo "== 3.7 Démarrage"
  systemctl start tomcat
  sleep 10
  systemctl is-active tomcat
  pgrep -af 'org.apache.catalina' | cut -c1-80
}

nettoyer
secret
service_java21
pilote
jndi
demarrer
echo "Terminé. Déployer le WAR avec 04-deploiement.sh"
