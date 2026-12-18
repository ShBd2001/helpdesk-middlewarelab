# Phase 0 - Matrice des flux

Principe : tout est bloqué par défaut sur chaque VM, on ouvre seulement les flux ci-dessous, et
seulement pour la source indiquée.

| N° | Source | Destination | Port | Protocole | Sens | Justification |
|---|---|---|---|---|---|---|
| F1 | Postes utilisateurs 192.168.118.0/24 | srv1 | 8080 | TCP / HTTP | entrant sur srv1 | accès à l'application /helpdesk |
| F2 | srv1 (192.168.118.128) | srv2 | 5432 | TCP / PostgreSQL | srv1 -> srv2 | requêtes SQL de l'application (JDBC) |
| F3 | Poste admin (192.168.118.1) | srv1, srv2, srv3 | 22 | TCP / SSH | entrant | administration |
| F4 | srv2 | srv3 | 22 | TCP / SSH (rsync) | srv2 -> srv3 | envoi des sauvegardes de la base |
| F5 | srv1 | srv3 | 22 | TCP / SSH (rsync) | srv1 -> srv3 | envoi des sauvegardes WAR + config |
| F6 | srv1, srv2, srv3 | serveurs NTP | 123 | UDP / NTP | sortant | synchronisation de l'heure |
| F7 | srv1, srv2, srv3 | dépôts (Rocky, Apache, Maven) | 443 | TCP / HTTPS | sortant | installation des paquets |
| - | Postes utilisateurs | srv2 | 5432 | - | **interdit** | un poste ne doit jamais accéder à la base |
| - | Postes utilisateurs | srv1 | 8005, /manager | - | **interdit** | admin Tomcat non exposée |

Pour le socle B (WildFly / MySQL) il faudra ajouter : poste admin -> WildFly 9990 (console de
gestion) et WildFly -> MySQL 3306.

## Règles de pare-feu (firewalld)

srv1 :

```bash
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.168.118.1/32" service name="ssh" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.168.118.0/24" port port="8080" protocol="tcp" accept'
sudo firewall-cmd --permanent --remove-service=ssh
sudo firewall-cmd --reload
```

srv2 :

```bash
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.168.118.1/32" service name="ssh" accept'
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.168.118.128/32" port port="5432" protocol="tcp" accept'
sudo firewall-cmd --permanent --remove-service=ssh
sudo firewall-cmd --reload
```

srv3 :

```bash
for src in 192.168.118.1 192.168.118.128 192.168.118.129; do
  sudo firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=$src/32 service name=ssh accept"
done
sudo firewall-cmd --permanent --remove-service=ssh
sudo firewall-cmd --reload
```

On ajoute la règle SSH pour mon PC **avant** d'enlever le service ssh général, et on teste une
nouvelle connexion avant de fermer la session, pour ne pas se bloquer.

## Deuxième protection côté PostgreSQL

Même si le pare-feu était mal configuré, PostgreSQL refuse les connexions qui ne viennent pas de
srv1.

`postgresql.conf` :

```
listen_addresses = 'localhost,192.168.118.129'
password_encryption = scram-sha-256
```

`pg_hba.conf` :

```
# TYPE  DATABASE  USER          ADDRESS             METHOD
local   all       postgres                          peer
host    helpdesk  helpdesk_app  192.168.118.128/32  scram-sha-256
host    all       all           0.0.0.0/0           reject
```

## Tests prévus

| Test | Depuis | Commande | Résultat attendu |
|---|---|---|---|
| résolution du nom de la base | srv1 | `getent hosts db-host` | 192.168.118.129 |
| port SQL autorisé | srv1 | `nc -vz db-host 5432` | connecté |
| port SQL bloqué | PC | `Test-NetConnection 192.168.118.129 -Port 5432` | False |
| application | PC | `curl.exe -I http://192.168.118.128:8080/helpdesk/health` | 200 |
| manager bloqué | PC | `http://192.168.118.128:8080/manager/html` | 403 |
