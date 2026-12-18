# HelpDesk - MiddlewareLab

Projet fil rouge du module Middleware (formation DevOps NextOps).

Le but est de mettre en service l'application HelpDesk (gestion de tickets) sur un premier socle
Tomcat / PostgreSQL, de faire la mise à jour V1 -> V2, de mettre en place les sauvegardes, puis de
migrer vers un socle WildFly / MySQL.

## Organisation du dépôt

```
docs/
  phase0-conception/     dossier de conception (à valider avant toute installation)
    01-hypotheses.md
    02-architecture-physique.md
    03-matrice-des-flux.md
    04-architecture-logique.md
    schemas/             schémas draw.io (.drawio + export .png)
```

Les dossiers suivants seront ajoutés au fur et à mesure des phases :

- `config/` : fichiers de configuration Tomcat et PostgreSQL (sans mot de passe)
- `scripts/` : scripts Bash (déploiement, sauvegarde, restauration, rollback)
- `docs/tests/` : preuves de tests et problèmes rencontrés

## Avancement

| Phase | Contenu | Statut |
|---|---|---|
| 0 | Conception : architectures physique et logique, matrice des flux | En cours de validation |
| 1 | Analyse du zip et des WAR V1 / V2 | Fait (voir hypothèses) |
| 2 | Installation socle A Tomcat / PostgreSQL | À faire |
| 3 | Mise à jour V1 -> V2 et rollback | À faire |
| 4 | Sauvegarde, restauration | À faire |
| 5 | Migration vers WildFly / MySQL | À faire |

## Règles

- Aucun mot de passe dans le dépôt (voir `.gitignore`).
- Les WAR ne sont pas versionnés, seulement leurs empreintes SHA-256.
