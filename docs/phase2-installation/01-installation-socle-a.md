# Phase 2 - Installation du socle A (Tomcat 10.1 / PostgreSQL 16)

Date : 22/12/2026

| VM | Adresse | Rôle |
|---|---|---|
| srv1 | 192.168.118.128 | Tomcat 10.1 (application HelpDesk) |
| srv2 | 192.168.118.129 | PostgreSQL 16 (base helpdesk) |
| srv3 | 192.168.118.130 | stockage des sauvegardes |

Les scripts sont dans `scripts/phase2/`, les fichiers de configuration (sans secret) dans
`configuration/` et les captures d'écran dans `preuves/phase2/`.

## Point de départ

Les trois VM ont servi pendant les TP du module, il restait donc des services en marche :

- srv1 (Rocky 9.9, 1,2 Go de RAM) : httpd, mysqld, postgresql, tomcat et wildfly tournaient en
  même temps, il ne restait qu'environ 100 Mo de mémoire libre. Java 17 et Java 21 étaient installés ;
- srv2 (environ 730 Mo de RAM) : aucun service, seulement le client PostgreSQL ;
- srv3 (2,3 Go de RAM) : postgresql et mysqld tournaient.

J'ai désactivé tout ce qui ne correspond pas au rôle de chaque VM. Sur srv1, seul Tomcat est
resté et la mémoire libre est passée à environ 750 Mo.

## Étapes réalisées

| Étape | VM | Ce qui a été fait | Script |
|---|---|---|---|
| 0 | les 3 | état des lieux, arrêt des services des TP (httpd, mysqld, wildfly, postgresql selon la VM) | 00-nettoyage-services.sh |
| 1 | les 3 | noms `srv1/2/3.helpdesk.lab`, `/etc/hosts` avec les alias db-host et backup-host, chrony, compte `hdbackup` sur srv3 | 01-socle-commun.sh |
| 2 | srv2 | PostgreSQL 16.16 qui écoute sur 192.168.118.129, `pg_hba` limité à srv1, rôle `helpdesk_app`, base `helpdesk`, schéma V1 | 02-postgresql.sh |
| 3 | srv1 | Tomcat sur Java 21, mot de passe dans `/etc/tomcat/helpdesk.env` (600 root), pilote pgJDBC 42.7.15, ressource JNDI `jdbc/HelpDeskDS` | 03-tomcat.sh |
| 4 | srv1 | déploiement de helpdesk-v1.war après contrôle de l'empreinte, tests de `/health` et `/tickets`, création d'un ticket | 04-deploiement.sh |
| 5 | les 3 | pare-feu selon la matrice des flux, SSH sans root, manager Tomcat accessible en local seulement | 05-securite.sh |

Empreintes SHA-256 :

- helpdesk-v1.war : `131833743135868f561b37a4e9d4eb12be52766395b4a0767e9050e58f609a31`
- postgresql-42.7.15.jar : `9776fca62dfc84f312d5c1aff9791f6f3cf56d518a8eca4a3a8dca7a95ef8881`
  (le fichier SHA-1 publié sur Maven Central a aussi été vérifié)

## Tests de l'application

| Test | Commande | Attendu | Résultat |
|---|---|---|---|
| Java utilisé par Tomcat | `pgrep -af org.apache.catalina` | jre-21-openjdk | OK |
| Connexion à la base depuis srv1 | `psql -h db-host -U helpdesk_app -d helpdesk` | helpdesk_app | OK |
| Droits limités de helpdesk_app | `CREATE TABLE test (...)` | droit refusé | OK |
| Santé de l'application | `curl -i .../helpdesk/health` | 200 database reachable | OK |
| Page des tickets | navigateur du PC | page V1 | OK |
| Écriture en base | ticket créé, puis `SELECT` sur srv2 | ticket présent | OK |
| Redémarrage de Tomcat | `systemctl restart tomcat` | aucune erreur GRAVE | OK |

## Tests des flux

| Flux | Depuis | Vers | Attendu | Résultat |
|---|---|---|---|---|
| F1 | PC | srv1:8080 /helpdesk/health | 200 | OK |
| F2 | srv1 | srv2:5432 | ouvert | OK |
| F4 | srv2 | srv3:22 | ouvert | OK |
| F5 | srv1 | srv3:22 | ouvert | OK |
| interdit | PC | srv2:5432 | bloqué | OK (le ping passe, le port est fermé) |
| interdit | PC | srv1:8180 et 9990 (anciens ports WildFly) | bloqué | OK |
| interdit | PC | srv1:8080/manager/html | 403 | OK |
| interdit | PC | ssh root@srv1 | Permission denied | OK |

## Problèmes rencontrés

1. **Script `provision_account_database.sql` fourni avec le projet** : il utilise `\prompt -s`,
   que psql 16 ne reconnaît pas (le prompt affichait "-s"). J'ai créé le rôle à la main et saisi
   le mot de passe avec `\password`. Avantage : le mot de passe n'apparaît pas dans l'historique.
2. **Mot de passe trop court** : le premier mot de passe de `helpdesk_app` faisait 4 caractères.
   Je m'en suis rendu compte avec la taille du fichier `helpdesk.env` (26 octets). Je l'ai changé
   avant la mise en service, d'abord sur srv2 avec `\password`, puis dans `helpdesk.env` sur srv1.
3. **Erreur GRAVE au premier démarrage de Tomcat** : `helpdesk.xml` était en place mais pas
   encore le WAR. L'erreur a disparu après le déploiement et ne revient pas au redémarrage.
4. **Horloge de srv2 en retard d'environ 3 h** après une mise en pause de la VM
   (`System clock synchronized: no`). Le ticket n°1 a donc une heure fausse (14:37 au lieu de
   17:49 environ). J'ai corrigé avec chrony et les 3 VM sont maintenant synchronisées. Je n'ai pas
   modifié la date du ticket.
5. **Règles de pare-feu restées des TP** sur srv1 et srv3 : FTP, ports WildFly 8180 et 9990,
   services http et cockpit, règles MySQL et PostgreSQL inutiles. Je les ai toutes retirées, il ne
   reste que les flux de la matrice.
6. **`PermitRootLogin no` sans effet** : le fichier `01-permitrootlogin.conf`, créé par
   l'installateur de Rocky, contient `PermitRootLogin yes` et il est lu avant le mien. Comme sshd
   garde la première valeur qu'il trouve, c'est elle qui s'appliquait. J'ai déplacé ce fichier dans
   `/root` et vérifié la configuration réelle avec `sshd -T`.

## Suite

- Phase 3 : passage en V2 (`V2__evolution.sql`, `V2__permissions.sql`, helpdesk-v2.war), puis
  retour en V1.
- Phase 4 : sauvegardes vers srv3 avec le compte `hdbackup`, et test de restauration.
