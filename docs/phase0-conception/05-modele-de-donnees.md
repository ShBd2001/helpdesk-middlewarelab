# Phase 0 - Modèle de données

Les scripts SQL fournis (`database/postgresql/`) définissent le modèle. La V2 ajoute une colonne
et une table, sans rien supprimer : les données V1 sont conservées.

## V1 - table `tickets`

| Colonne | Type | Contrainte |
|---|---|---|
| id | BIGINT (identity) | clé primaire |
| requester | VARCHAR(120) | obligatoire |
| title | VARCHAR(180) | obligatoire |
| description | TEXT | obligatoire |
| priority | VARCHAR(16) | LOW, NORMAL, HIGH, CRITICAL |
| status | VARCHAR(16) | OPEN, IN_PROGRESS, RESOLVED, CLOSED (défaut OPEN) |
| created_at | TIMESTAMPTZ | défaut : date de création |

## V2 - évolution

- Nouvelle colonne `tickets.assigned_team` VARCHAR(80), obligatoire, valeur par défaut `'N1'`.
- Nouvelle table `ticket_history` :

| Colonne | Type | Contrainte |
|---|---|---|
| id | BIGINT (identity) | clé primaire |
| ticket_id | BIGINT | clé étrangère vers tickets(id), ON DELETE CASCADE |
| old_status | VARCHAR(16) | vide pour la création du ticket |
| new_status | VARCHAR(16) | obligatoire, mêmes valeurs que status |
| changed_at | TIMESTAMPTZ | défaut : maintenant |
| changed_by | VARCHAR(120) | obligatoire |

Relation : un ticket a 0 à N lignes d'historique (1 -> 0..N).

En V2, le changement de statut et l'ajout dans l'historique sont faits dans la même transaction
(commit ou rollback ensemble), comme demandé dans le cahier des charges.

```
TICKETS (1) ----------< (0..N) TICKET_HISTORY
  id                           ticket_id
```

## Compte applicatif

`helpdesk_app` n'est pas superutilisateur. Il a seulement : CONNECT sur la base, USAGE sur le
schéma public, SELECT / INSERT / UPDATE / DELETE sur les tables de l'application et l'usage des
séquences. Les scripts de création des tables sont lancés avec `postgres`.

## Ordre des scripts

1. `provision_account_database.sql` (rôle + base, mot de passe demandé au clavier)
2. `V1__schema.sql` puis `V1__permissions.sql`
3. Au moment de la mise à jour, après sauvegarde : `V2__evolution.sql` puis `V2__permissions.sql`

## Compatibilité

| | Schéma V1 | Schéma V2 |
|---|---|---|
| WAR V1 | OK | OK (assigned_team prend 'N1') |
| WAR V2 | ne marche pas (colonne et table manquantes) | OK |

Donc : on applique le schéma V2 avant de déployer le WAR V2, et un retour du WAR en V1 ne
demande pas de restaurer la base.
