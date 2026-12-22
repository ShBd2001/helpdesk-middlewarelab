# Phase 0 - Socle cible B (WildFly / MySQL)

Première version, elle sera revue avant la migration. Le socle B est installé sur deux nouvelles VM
pour que les deux environnements soient bien séparés pendant la migration.

## Machines prévues

| VM | Nom d'hôte | IP (à confirmer) | Rôle | Composants |
|---|---|---|---|---|
| srv4 | srv4.helpdesk.lab | 192.168.118.131 | Middleware B | OpenJDK 21, WildFly 41 EE10, module driver MySQL |
| srv5 | srv5.helpdesk.lab | 192.168.118.132 | Base de données B | MySQL 8.4, base `helpdesk` |
| srv3 | (inchangé) | 192.168.118.130 | Sauvegardes | dossier séparé `/srv/backups/helpdesk-b/` |

## Flux du socle B

| N° | Source | Destination | Port | Protocole | Justification |
|---|---|---|---|---|---|
| B1 | Postes utilisateurs | srv4 | 8080 | TCP / HTTP | accès à /helpdesk |
| B2 | srv4 | srv5 | 3306 | TCP / MySQL | accès JDBC de l'application |
| B3 | Poste admin 192.168.118.1 | srv4 | 9990 | TCP / HTTP | console et CLI WildFly, admin uniquement |
| B4 | Poste admin 192.168.118.1 | srv4, srv5 | 22 | TCP / SSH | administration |
| B5 | srv4, srv5 | srv3 | 22 | TCP / SSH | sauvegardes |
| - | Postes utilisateurs | srv5 | 3306 | - | interdit |
| - | Postes utilisateurs | srv4 | 9990 | - | interdit |

## Ce qui change côté logique

- Le WAR contient déjà `WEB-INF/jboss-web.xml` : il fixe le contexte `/helpdesk` et relie
  `jdbc/HelpDeskDS` au nom JNDI WildFly `java:jboss/datasources/HelpDeskDS`.
- Le driver MySQL sera installé comme module WildFly, et le DataSource créé avec le CLI
  (`jboss-cli.sh`), pas dans le WAR.
- Les scripts SQL seront adaptés à MySQL (`TIMESTAMPTZ` et `GENERATED ... AS IDENTITY` n'existent
  pas tels quels), puis les données seront transférées de PostgreSQL vers MySQL.
