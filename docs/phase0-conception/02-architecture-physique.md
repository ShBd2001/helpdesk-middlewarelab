# Phase 0 - Architecture physique

![Architecture physique](docs/phase0-conception/schemas/architecture-logique.drawio.png)

## Machines

On sépare les rôles : une VM pour l'application, une VM pour la base, et une VM pour stocker les
sauvegardes.

| VM | Nom d'hôte | IP | Rôle | Ce qui est installé |
|---|---|---|---|---|
| srv1 | srv1.helpdesk.lab | 192.168.118.128 | Middleware | OpenJDK 21, Tomcat 10.1, driver pgJDBC, WAR HelpDesk |
| srv2 | srv2.helpdesk.lab | 192.168.118.129 | Base de données | PostgreSQL 16, base `helpdesk` |
| srv3 | srv3.helpdesk.lab | 192.168.118.130 | Sauvegardes | Dossier `/srv/backups/helpdesk` |
| PC | - | 192.168.118.1 | Poste utilisateur + admin | Navigateur, MobaXterm |

Toutes les VM ont une seule carte réseau (`ens33`) sur le réseau NAT VMware `192.168.118.0/24`.

Fichier `/etc/hosts` identique sur les 3 VM :

```
192.168.118.128  srv1.helpdesk.lab  srv1
192.168.118.129  srv2.helpdesk.lab  srv2  db-host
192.168.118.130  srv3.helpdesk.lab  srv3  backup-host
```

`db-host` est utilisé dans l'URL JDBC. Si la base change de machine, on modifie seulement
`/etc/hosts`.

## Comptes

| VM | Compte | Usage |
|---|---|---|
| srv1 | `tomcat` (compte système, nologin) | fait tourner Tomcat |
| srv2 | `postgres` | fait tourner PostgreSQL |
| srv2 | `helpdesk_app` (rôle SQL) | compte utilisé par l'application, pas superutilisateur |
| srv3 | `hdbackup` (connexion par clé SSH) | reçoit les sauvegardes |
| toutes | `sarah` (groupe wheel) | administration avec sudo |

Le détail des comptes, des droits sur les fichiers, des accès SSH et des droits SQL est dans
`07-comptes-et-droits.md`.

## Services et ports d'écoute

| Service | VM | Écoute sur | Remarque |
|---|---|---|---|
| Tomcat HTTP | srv1 | 0.0.0.0:8080 | accès utilisateurs, filtré par le pare-feu |
| Tomcat shutdown | srv1 | 127.0.0.1:8005 | local uniquement |
| Manager Tomcat | srv1 | /manager limité à 127.0.0.1 | accès admin par tunnel SSH |
| PostgreSQL | srv2 | localhost + 192.168.118.129:5432 | `listen_addresses` |
| SSH | toutes | 0.0.0.0:22 | filtré par le pare-feu |
