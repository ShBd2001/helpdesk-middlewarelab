# Scripts

Scripts Bash du projet, rangés par phase. On peut les relancer sans risque : chaque étape
regarde ce qui existe déjà avant de modifier quelque chose.

## Phase 2 - installation du socle A

| Script | VM | Rôle |
|---|---|---|
| `phase2/00-nettoyage-services.sh` | srv1, srv2, srv3 | arrête et désactive les services des TP qui ne servent pas sur la VM |
| `phase2/01-socle-commun.sh` | srv1, srv2, srv3 | nom d'hôte, /etc/hosts, mises à jour, heure ; compte hdbackup sur srv3 |
| `phase2/02-postgresql.sh` | srv2 | PostgreSQL 16, écoute, pg_hba, rôle helpdesk_app, base helpdesk, schéma V1, pare-feu |
| `phase2/03-tomcat.sh` | srv1 | Tomcat sur Java 21, fichier secret, pilote pgJDBC, ressource JNDI jdbc/HelpDeskDS |
| `phase2/04-deploiement.sh` | srv1 | contrôle l'empreinte d'un WAR, l'archive puis le déploie (V1, V2 et retour arrière) |
| `phase2/05-securite.sh` | srv1, srv2, srv3 | pare-feu selon la matrice des flux, SSH sans root, manager Tomcat en local |

Exemples :

```bash
sudo ./scripts/phase2/00-nettoyage-services.sh backup
sudo ./scripts/phase2/01-socle-commun.sh srv3
sudo ./scripts/phase2/02-postgresql.sh /tmp/helpdesk-sql
sudo ./scripts/phase2/03-tomcat.sh ~/helpdesk-middlewarelab
sudo ./scripts/phase2/04-deploiement.sh /tmp/helpdesk-v1.war 131833743135868f561b37a4e9d4eb12be52766395b4a0767e9050e58f609a31
sudo ./scripts/phase2/05-securite.sh srv1
```

Pour `05-securite.sh`, je garde toujours une session SSH ouverte et je teste une nouvelle
connexion avant de la fermer.

## Phase 3 - mise à jour V1 -> V2 et retour arrière

| Script | VM | Rôle |
|---|---|---|
| `phase3/01-sauvegarde-base.sh` | srv2 | sauvegarde la base avec `pg_dump -Fc` et vérifie qu'elle est lisible |
| `phase3/02-migration-v2.sh` | srv2 | applique les scripts SQL de la V2, chacun dans une seule transaction |

Le déploiement du WAR V2 et le retour en V1 se font avec `phase2/04-deploiement.sh`.

Les captures des résultats sont dans `preuves/`.
