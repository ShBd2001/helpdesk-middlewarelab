# Phase 0 - Hypothèses et périmètre

## Ce qu'on doit construire

Le socle A impose les versions suivantes :

| Composant | Version |
|---|---|
| Système | Rocky Linux 9 |
| Java | OpenJDK 21 |
| Middleware | Apache Tomcat 10.1.x (prévu : 10.1.62) |
| Base de données | PostgreSQL 16 |
| Driver JDBC | pgJDBC 42.7.x |
| Application | WAR V1 et V2 fournis dans le zip |

Les versions exactes (build, checksum) seront notées pendant l'installation.

## Hypothèses

1. Le labo tourne sur mon PC avec VMware Workstation, toutes les VM sont sur le réseau NAT
   `192.168.118.0/24`.
2. Mon PC (`192.168.118.1`) sert à la fois de poste utilisateur (navigateur) et de poste
   d'administration (SSH avec MobaXterm).
3. Il n'y a qu'un seul réseau. La séparation entre le réseau utilisateur et l'administration se
   fait donc par le filtrage : les ports d'admin n'acceptent que l'IP de mon PC.
4. Pas de serveur DNS dans le labo, la résolution des noms se fait avec `/etc/hosts` sur chaque VM.
5. L'heure est synchronisée avec `chronyd` sur toutes les VM (fuseau Europe/Paris).
6. Les sauvegardes sont envoyées sur une 3e VM (srv3), pour qu'elles ne restent pas sur la VM de
   la base.

## Analyse des WAR (phase 1)

J'ai ouvert les deux WAR (`unzip -l`) avant de commencer :

- pas de driver PostgreSQL dans `WEB-INF/lib` (seulement les librairies JSTL) ;
- pas de mot de passe ni d'adresse de base dans les fichiers ;
- l'application cherche sa connexion avec le nom JNDI `java:comp/env/jdbc/HelpDeskDS`
  (déclaré dans `WEB-INF/web.xml`) ;
- les classes sont compilées pour Java 21 (version de classe 65), donc Tomcat doit tourner avec
  Java 21, sinon erreur `UnsupportedClassVersionError` ;
- il y a aussi un `WEB-INF/jboss-web.xml`, déjà prévu pour la migration WildFly.

Empreintes SHA-256 :

```
131833743135868f561b37a4e9d4eb12be52766395b4a0767e9050e58f609a31  helpdesk-v1.war
a5a73d626047669eab61b458f7e8a3ce4b5cde1d12e41398149ff7aa01b31f83  helpdesk-v2.war
```
