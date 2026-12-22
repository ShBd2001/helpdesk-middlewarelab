# HelpDesk - MiddlewareLab

Projet fil rouge du module Middleware (formation DevOps NextOps).

Le but est de mettre en service l'application HelpDesk (gestion de tickets) sur un premier socle
Tomcat / PostgreSQL, de faire la mise à jour V1 -> V2, de mettre en place les sauvegardes, puis de
migrer vers un socle WildFly / MySQL.

## Organisation du dépôt

```
docs/
  phase0-conception/     dossier de conception (validé avant l'installation)
    01 à 07 (.md)        hypothèses, architectures, flux, données, socle B, comptes et droits
    schemas/             schémas draw.io
  phase2-installation/   déroulement de l'installation, tests et problèmes rencontrés
  phase3-mise-a-jour/    passage en V2 et retour arrière
scripts/
  phase2/                scripts d'installation, un par étape (00 à 05)
  phase3/                sauvegarde de la base et migration V2
configuration/
  tomcat/                service systemd, ressource JNDI, modèle du fichier secret
  ssh/                   durcissement SSH (srv1/srv2 et srv3)
preuves/
  phase2/, phase3/       captures d'écran des tests
```

Aucun mot de passe n'est versionné : le secret de la base est uniquement dans
`/etc/tomcat/helpdesk.env` sur srv1 (voir `.gitignore`).

## Étapes du projet

| Phase | Contenu |
|---|---|
| 0 | Conception : architectures, matrice des flux, comptes et droits |
| 1 | Analyse du zip et des WAR V1 / V2 |
| 2 | Installation du socle A Tomcat / PostgreSQL |
| 3 | Mise à jour V1 -> V2 et retour arrière |
| 4 | Sauvegarde et restauration |
| 5 | Migration vers WildFly / MySQL |

## Règles

- Aucun mot de passe dans le dépôt (voir `.gitignore`).
- Les WAR ne sont pas versionnés, seulement leurs empreintes SHA-256.
