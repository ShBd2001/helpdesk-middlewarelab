# Phase 3 - Mise à jour V1 -> V2 et retour arrière

Objectif : passer l'application en V2 sans perdre de données, puis revenir en V1 comme si la V2
posait problème en production.

Ce qui change avec la V2 :

- une colonne `assigned_team` dans `tickets` (équipe en charge, `N1` par défaut) ;
- une table `ticket_history` qui garde chaque changement de statut (ancien statut, nouveau
  statut, qui, quand) ;
- dans l'application : choix de l'équipe à la création et changement de statut.

Les scripts sont dans `scripts/phase3/` et le déploiement utilise `scripts/phase2/04-deploiement.sh`.
Les captures sont dans `preuves/phase3/`.

## Déroulement

| Étape | VM | Ce qui a été fait |
|---|---|---|
| 1 | srv1, srv2 | contrôle de l'empreinte du WAR V2, présence des scripts SQL V2 |
| 2 | srv2 | sauvegarde de la base avec `pg_dump -Fc`, vérifiée avec `pg_restore -l`, état de la base noté (1 table, 7 colonnes, 1 ticket) |
| 3 | srv2 | lecture puis exécution de `V2__evolution.sql` et `V2__permissions.sql`, chacun dans une seule transaction |
| 4 | srv1 | test de la V1 sur la base passée en V2, puis déploiement du WAR V2 |
| 5 | PC, srv2 | tests de la V2 : ticket avec une équipe, changements de statut, historique en base |
| 6 | srv1 | retour au WAR V1, sans restaurer la base |
| 7 | PC, srv2 | vérification que toutes les données sont conservées et que la V1 peut encore créer des tickets |

Empreintes SHA-256 :

- helpdesk-v2.war : `a5a73d626047669eab61b458f7e8a3ce4b5cde1d12e41398149ff7aa01b31f83`
- sauvegarde helpdesk-avant-v2.dump : `e5b39fd95cc9078304b5da616180abee237e1c3467e973a8ca82644c537f8c00`

Les deux WAR restent archivés dans `/opt/releases/helpdesk/` (root, 644), ce qui permet de
revenir en arrière sans rien télécharger.

## Pourquoi `pg_dump -Fc`

Le format custom est compressé et `pg_restore` peut s'en servir pour tout restaurer ou seulement
une table. Avec `pg_restore -l`, on peut lister le contenu de la sauvegarde et vérifier qu'elle est
lisible, et pas seulement qu'un fichier existe.

## Pourquoi chaque script SQL dans une seule transaction

Avec `psql -1 -v ON_ERROR_STOP=1`, le script s'arrête à la première erreur et tout ce qu'il avait
déjà fait est annulé. La base ne peut donc pas se retrouver à moitié en V2.

## Tests de la V2

| Test | Attendu | Résultat |
|---|---|---|
| `/health` | 200 HelpDesk V2 | OK |
| ticket n°1 (créé en V1) | toujours présent, équipe N1 ajoutée par la migration | OK |
| création du ticket n°2 avec l'équipe « Base de données » | ticket enregistré avec son équipe | OK |
| passage du ticket n°2 en IN_PROGRESS puis RESOLVED | statut mis à jour | OK |
| `ticket_history` | 3 lignes pour le ticket n°2 : vide -> OPEN, OPEN -> IN_PROGRESS, IN_PROGRESS -> RESOLVED | OK |
| droits de helpdesk_app sur `ticket_history` | arwd (lecture, ajout, modification, suppression) | OK |

Le ticket n°1 n'a pas d'historique, car il a été créé par la V1. Dans l'historique, la création
est attribuée au demandeur saisi (Sarah) et les changements de statut à `training-user` :
l'application n'a pas de connexion utilisateur et utilise ce nom fixe.

## Retour arrière

J'ai redéployé `helpdesk-v1.war` depuis `/opt/releases/helpdesk/` **sans restaurer la base**.

C'est possible parce que la V2 ne fait qu'ajouter des choses : une colonne avec une valeur par
défaut et une nouvelle table. Rien n'est supprimé ni renommé. Je l'ai vérifié avant de déployer la
V2 : la V1 répondait toujours `database reachable` alors que la base était déjà en V2.

Restaurer `helpdesk-avant-v2.dump` aurait fait perdre le ticket n°2 et son historique, créés après
la sauvegarde. Cette sauvegarde sert uniquement si la base elle-même est abîmée.

| Test après retour en V1 | Attendu | Résultat |
|---|---|---|
| `/health` et page des tickets | V1, VERSION 1.0 | OK |
| tickets n°1 et n°2 | présents, statut RESOLVED du n°2 conservé | OK |
| création du ticket n°3 avec la V1 | enregistré, équipe N1 par défaut | OK |
| `ticket_history` | toujours 3 lignes | OK |

## Problèmes rencontrés

1. **Erreur 400 à la création d'un ticket juste après le passage en V2.** Le navigateur affichait
   encore le formulaire de la V1, sans le champ équipe. La V2 rend ce champ obligatoire et refuse
   la requête. C'est le bon comportement : elle n'enregistre pas un ticket incomplet.
2. **Page restée en V1 alors que `/health` répondait V2.** Dans les deux WAR fournis,
   `WEB-INF/views/tickets.jsp` a exactement la même date alors que le contenu est différent.
   Tomcat compile les JSP une seule fois dans `work/` et ne les recompile que si la date change :
   il gardait donc la page de la V1. Le servlet, lui, avait une date différente, d'où `/health` en
   V2. Correction : arrêt de Tomcat, suppression de `webapps/helpdesk` et de
   `work/Catalina/localhost/helpdesk`, redémarrage. Ce nettoyage est maintenant fait à chaque
   déploiement par `04-deploiement.sh`.

## Commandes pour refaire la phase

```bash
# srv2
sudo ./scripts/phase3/01-sauvegarde-base.sh avant-v2
sudo ./scripts/phase3/02-migration-v2.sh /tmp/helpdesk-sql

# srv1 : passage en V2
sudo ./scripts/phase2/04-deploiement.sh /tmp/helpdesk-v2.war a5a73d626047669eab61b458f7e8a3ce4b5cde1d12e41398149ff7aa01b31f83

# srv1 : retour en V1
sudo ./scripts/phase2/04-deploiement.sh /opt/releases/helpdesk/helpdesk-v1.war 131833743135868f561b37a4e9d4eb12be52766395b4a0767e9050e58f609a31
```
