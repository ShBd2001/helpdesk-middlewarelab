# Phase 0 - Architecture logique

![Architecture logique](schemas/architecture-logique.png)

## Parcours d'une requête

1. Le navigateur appelle `http://srv1:8080/helpdesk/tickets`.
2. Le Connector HTTP de Tomcat (port 8080) reçoit la requête et l'envoie à l'application
   `/helpdesk`.
3. `HelpDeskServlet` traite la demande (liste, création, changement de statut).
4. `TicketDao` prépare les requêtes SQL.
5. Pour avoir une connexion, l'application fait un lookup JNDI sur
   `java:comp/env/jdbc/HelpDeskDS`.
6. Tomcat lui donne une connexion du pool (DataSource DBCP2).
7. Le driver pgJDBC envoie la requête à PostgreSQL sur srv2, port 5432.
8. La réponse remonte dans l'autre sens et la page `tickets.jsp` est affichée.

## Couches de l'application

| Couche | Composant | Rôle |
|---|---|---|
| Présentation | `WEB-INF/views/tickets.jsp`, `assets/helpdesk.css` | affichage |
| Traitement | `HelpDeskServlet` (`/tickets`, `/health`) | reçoit les requêtes, vérifie les données |
| Persistance | `TicketDao` | requêtes SQL, transaction en V2 |
| Données | base `helpdesk` sur srv2 | tables `tickets` et `ticket_history` (V2) |

## Comment l'application obtient sa connexion

L'application ne connaît ni l'adresse de la base, ni le mot de passe, ni le driver. Elle demande
seulement une connexion par son nom JNDI, et c'est Tomcat qui s'occupe du reste.

| Élément | Où | Rôle |
|---|---|---|
| `resource-ref` | `WEB-INF/web.xml` (dans le WAR) | l'appli déclare qu'elle a besoin de `jdbc/HelpDeskDS` |
| JNDI | Tomcat | annuaire : relie le nom `jdbc/HelpDeskDS` à la ressource configurée sur le serveur |
| `Resource` (DataSource) | `conf/Catalina/localhost/helpdesk.xml` | URL `jdbc:postgresql://db-host:5432/helpdesk`, compte `helpdesk_app` |
| Pool DBCP2 | Tomcat | garde 2 à 20 connexions ouvertes, les teste avec `SELECT 1` |
| Driver pgJDBC | `/opt/tomcat/current/lib/` | parle le protocole PostgreSQL ; un seul exemplaire, pas dans le WAR |

## Fichiers de configuration

| VM | Fichier | Contenu |
|---|---|---|
| srv1 | `/etc/systemd/system/tomcat.service` | compte tomcat, JAVA_HOME Java 21 |
| srv1 | `/opt/tomcat/current/conf/Catalina/localhost/helpdesk.xml` | déclaration du DataSource |
| srv1 | `/opt/tomcat/current/lib/postgresql-42.7.x.jar` | driver JDBC |
| srv1 | `/opt/tomcat/current/webapps/manager/META-INF/context.xml` | manager limité à 127.0.0.1 |
| srv2 | `postgresql.conf`, `pg_hba.conf` | écoute et accès autorisés |

## Mot de passe de la base

Le mot de passe n'est ni dans le WAR, ni dans le dépôt Git. Il est stocké dans un seul fichier
sur srv1, `/etc/tomcat/helpdesk.env` (droits 600, root). Le service systemd le charge
(`EnvironmentFile=`) et `helpdesk.xml` utilise une variable `${HELPDESK_DB_PASSWORD}`.

Cette méthode sera testée en phase 2. Si elle ne marche pas, solution de repli : mot de passe dans
`helpdesk.xml` avec des droits limités (640 root:tomcat) et fichier exclu de Git.

## Contrôle de santé et logs

- `/helpdesk/health` prend une connexion dans le pool et fait `SELECT 1` : un code 200 prouve que
  toute la chaîne fonctionne jusqu'à la base.
- Logs Tomcat : `journalctl -u tomcat`, `logs/catalina.*.log`, `logs/localhost.*.log`,
  `logs/localhost_access_log.*.txt`.
- Logs PostgreSQL : activer `log_connections` et `log_disconnections` pour voir les connexions
  acceptées ou refusées.
