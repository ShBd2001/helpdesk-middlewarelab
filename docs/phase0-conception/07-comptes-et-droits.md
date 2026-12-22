# Phase 0 - Comptes et droits

Principe : chaque compte a un seul usage et seulement les droits dont il a besoin (moindre
privilège). On sépare :

- les **comptes nominatifs** : une personne (moi, `sarah`) qui administre avec `sudo` ;
- les **comptes de service** : un programme (Tomcat, PostgreSQL), sans mot de passe ni shell ;
- les **comptes applicatifs** : le compte SQL utilisé par l'application, sans droits
  d'administration.

Personne ne se connecte directement en `root`.

## 1. Comptes système Linux

| VM | Compte | Type | Shell | Home | Groupes | sudo | Usage |
|---|---|---|---|---|---|---|---|
| srv1, srv2, srv3 | `sarah` | nominatif | /bin/bash | /home/sarah | wheel | oui | administration |
| srv1, srv2, srv3 | `root` | système | /bin/bash | /root | - | - | pas de connexion SSH directe |
| srv1 | `tomcat` | service (`--system`) | /sbin/nologin | /opt/tomcat | tomcat | non | exécute Tomcat |
| srv2 | `postgres` | service (créé par le paquet) | /bin/bash | /var/lib/pgsql | postgres | non | exécute PostgreSQL, sauvegardes `pg_dump` |
| srv3 | `hdbackup` | service | /bin/bash (rsync) | /srv/backups | hdbackup | non | reçoit les sauvegardes, clé SSH uniquement |

Création des comptes de service :

```bash
# srv1
sudo useradd --system --home-dir /opt/tomcat --shell /sbin/nologin tomcat
# srv3
sudo useradd --system --home-dir /srv/backups --create-home --shell /bin/bash hdbackup
sudo passwd -l hdbackup        # mot de passe verrouillé : connexion par clé seulement
```

Le compte `postgres` est créé automatiquement par l'installation de PostgreSQL.

## 2. Accès SSH et sudo

Fichier `/etc/ssh/sshd_config.d/10-helpdesk.conf` :

| VM | Paramètres |
|---|---|
| srv1, srv2 | `PermitRootLogin no` · `AllowUsers sarah` |
| srv3 | `PermitRootLogin no` · `AllowUsers sarah hdbackup` |

- `sarah` se connecte depuis le PC (192.168.118.1), avec mot de passe ou clé SSH, puis utilise
  `sudo` (groupe `wheel`).
- `hdbackup` n'accepte que deux clés, celle de srv1 et celle de srv2, limitées par adresse IP
  dans `~hdbackup/.ssh/authorized_keys` :

```
from="192.168.118.129",restrict ssh-ed25519 AAAA... postgres@srv2
from="192.168.118.128",restrict ssh-ed25519 AAAA... root@srv1
```

`restrict` interdit le tunnel, le transfert de ports et le terminal interactif : la clé sert
seulement à copier les fichiers de sauvegarde.

- Les comptes de service (`tomcat`, `postgres`, `hdbackup`) n'ont aucun droit `sudo`.

## 3. Droits sur les fichiers

### srv1 (Tomcat)

| Chemin | Propriétaire | Droits | Pourquoi |
|---|---|---|---|
| /opt/tomcat | tomcat:tomcat | 750 | seul tomcat (et root) peut lire l'installation |
| /opt/tomcat/current/conf | tomcat:tomcat | 750, fichiers 640 | configuration non lisible par les autres |
| /opt/tomcat/current/conf/Catalina/localhost/helpdesk.xml | tomcat:tomcat | 640 | déclaration du DataSource, sans mot de passe |
| /opt/tomcat/current/lib/postgresql-42.7.x.jar | root:root | 644 | driver, tomcat le lit mais ne peut pas le modifier |
| /opt/tomcat/current/webapps | tomcat:tomcat | 750 | WAR déployés (déposés avec `install -o tomcat -m 640`) |
| /opt/tomcat/current/logs | tomcat:tomcat | 750 | journaux de Tomcat |
| /etc/tomcat/helpdesk.env | root:root | 600 | **mot de passe de la base**, lu par systemd au démarrage |
| /etc/systemd/system/tomcat.service | root:root | 644 | définition du service |
| /opt/releases | root:root | 755, WAR 644 | WAR V1 et V2 archivés + fichier SHA256SUMS |
| /opt/helpdesk-ops/bin | root:root | 750 | scripts d'exploitation (lancés avec sudo) |
| /var/log/helpdesk-ops | root:root | 750 | journaux des scripts |

### srv2 (PostgreSQL)

| Chemin | Propriétaire | Droits | Pourquoi |
|---|---|---|---|
| /var/lib/pgsql/data | postgres:postgres | 700 | données de la base (droits imposés par PostgreSQL) |
| /var/lib/pgsql/data/postgresql.conf | postgres:postgres | 600 | configuration |
| /var/lib/pgsql/data/pg_hba.conf | postgres:postgres | 600 | règles d'accès |
| /var/lib/pgsql/backups | postgres:postgres | 700 | dumps locaux avant envoi sur srv3 |
| /var/lib/pgsql/.ssh/id_ed25519 | postgres:postgres | 600 | clé pour envoyer les dumps vers srv3 |

### srv3 (sauvegardes)

| Chemin | Propriétaire | Droits | Pourquoi |
|---|---|---|---|
| /srv/backups/helpdesk | hdbackup:hdbackup | 750 | racine des sauvegardes |
| /srv/backups/helpdesk/db, app, config | hdbackup:hdbackup | 750, fichiers 640 | une sous-arborescence par type |
| /srv/backups/.ssh/authorized_keys | hdbackup:hdbackup | 600 | les deux clés autorisées |

## 4. Comptes PostgreSQL

| Rôle | Attributs | Connexion autorisée | Usage |
|---|---|---|---|
| `postgres` | SUPERUSER | uniquement en local sur srv2 (`peer`) | administration, création des tables, sauvegardes |
| `helpdesk_app` | LOGIN, NOSUPERUSER, NOCREATEDB, NOCREATEROLE, CONNECTION LIMIT 25 | depuis 192.168.118.128 seulement, base `helpdesk`, `scram-sha-256` | compte de l'application |

`CONNECTION LIMIT 25` laisse un peu de marge au-dessus du pool Tomcat (20 connexions maximum).

### Droits de helpdesk_app (scripts `V1__permissions.sql` et `V2__permissions.sql`)

| Objet | Droits accordés |
|---|---|
| base `helpdesk` | CONNECT |
| schéma `public` | USAGE (pas CREATE) |
| table `tickets` | SELECT, INSERT, UPDATE, DELETE |
| table `ticket_history` (V2) | SELECT, INSERT, UPDATE, DELETE |
| séquences du schéma | USAGE, SELECT |
| futures tables créées par postgres | mêmes droits (`ALTER DEFAULT PRIVILEGES`) |

Ce que `helpdesk_app` **ne peut pas** faire : créer, modifier ou supprimer une table (pas de
`CREATE`, il n'est propriétaire de rien), créer une base ou un rôle, se connecter à une autre base,
se connecter depuis une autre machine que srv1.

Durcissement en plus des scripts fournis :

```sql
REVOKE CONNECT ON DATABASE helpdesk FROM PUBLIC;   -- seuls les rôles autorisés se connectent
ALTER ROLE helpdesk_app CONNECTION LIMIT 25;
```

Sous PostgreSQL 16, le droit `CREATE` sur le schéma `public` n'est plus donné à tout le monde par
défaut : `helpdesk_app` ne peut donc pas créer de table.

## 5. Comptes Tomcat (Manager)

Dans le socle A, les déploiements se font par les scripts (copie du WAR), pas par le Manager.

- `conf/tomcat-users.xml` : **aucun utilisateur** déclaré.
- Le Manager reste limité à `127.0.0.1` (filtre IP dans `webapps/manager/META-INF/context.xml`).
- Si on en a besoin plus tard : un seul compte `hd-admin`, rôle `manager-gui` uniquement, accès
  par tunnel SSH. Jamais `manager-gui` et `manager-script` sur le même compte.

## 6. Secrets : où ils sont et qui peut les lire

| Secret | Où | Qui peut le lire |
|---|---|---|
| mot de passe de `helpdesk_app` | `/etc/tomcat/helpdesk.env` sur srv1 (600 root) | root ; transmis au processus Tomcat par systemd |
| mot de passe de `helpdesk_app` (haché) | catalogue PostgreSQL (`scram-sha-256`) | superutilisateur postgres |
| clé privée SSH de sauvegarde (srv2) | /var/lib/pgsql/.ssh/id_ed25519 (600) | postgres |
| clé privée SSH de sauvegarde (srv1) | /root/.ssh/id_ed25519 (600) | root |
| mot de passe de `sarah` | /etc/shadow (haché) | root |

Aucun secret dans le WAR, dans Git, dans les scripts ou dans les journaux. Le `.gitignore` du dépôt
bloque `*.env` et `.pgpass`.

## 7. Qui peut faire quoi

| Action | sarah (sudo) | tomcat | postgres | helpdesk_app | hdbackup |
|---|---|---|---|---|---|
| Démarrer / arrêter Tomcat | oui (`systemctl`) | non | - | - | - |
| Déployer un WAR | oui (script) | - | - | - | - |
| Modifier la configuration Tomcat | oui | non | - | - | - |
| Lire / écrire des tickets | non (pas de compte SQL) | via l'application | oui | oui | - |
| Créer / modifier des tables (V1, V2) | via `sudo -u postgres` | - | oui | **non** | - |
| Faire une sauvegarde de la base | via `sudo -u postgres` | - | oui | non | - |
| Restaurer la base | via `sudo -u postgres` | - | oui | non | - |
| Stocker les sauvegardes sur srv3 | - | - | envoie | - | reçoit |

## 8. Socle B (WildFly / MySQL)

Première version, elle sera revue avant la migration.

| VM | Compte | Type | Usage |
|---|---|---|---|
| srv4 | `wildfly` (system, nologin) | service | exécute WildFly |
| srv4 | `wfadmin` (ManagementRealm, créé avec `add-user.sh`) | admin WildFly | console et CLI sur 9990, depuis 192.168.118.1 uniquement |
| srv5 | `mysql` | service | exécute MySQL |
| srv5 | `root@localhost` (MySQL) | admin SQL | administration en local uniquement |
| srv5 | `helpdesk_app@'192.168.118.131'` (MySQL) | applicatif | SELECT, INSERT, UPDATE, DELETE sur `helpdesk.*` seulement |

## 9. Vérifications

```bash
getent passwd tomcat hdbackup                     # shell nologin / clé uniquement
sudo -u tomcat cat /etc/tomcat/helpdesk.env       # doit échouer : Permission denied
sudo sshd -T | grep -E 'permitrootlogin|allowusers'
sudo -u postgres psql -c '\du helpdesk_app'       # pas Superuser, Create role, Create DB
sudo -u postgres psql -d helpdesk -c '\dp'        # droits sur tickets / ticket_history
# depuis srv1, avec helpdesk_app : doit échouer
psql -h db-host -U helpdesk_app -d helpdesk -c 'CREATE TABLE test(id int);'
```
