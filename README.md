# Infrastructure web en code : Packer, Vagrant, Nginx HTTPS

Hébergement d'une application PHP et MariaDB décrit entièrement en code : une box Debian construite par Packer, quatre VM créées par Vagrant, un reverse proxy Nginx qui termine TLS et répartit la charge, des sauvegardes vérifiées de la base vers l'hôte.

![Vagrant](https://img.shields.io/badge/Vagrant-VirtualBox-1f2937) ![Packer](https://img.shields.io/badge/Packer-HCL2%20%2B%20preseed-1f2937) ![Nginx](https://img.shields.io/badge/Nginx-TLS%201.2%2F1.3-1f2937) ![MariaDB](https://img.shields.io/badge/MariaDB-mysqldump-1f2937) ![Debian](https://img.shields.io/badge/Debian-12-1f2937)

![Architecture](docs/diagrams/architecture.svg)

> **English summary.** Web hosting stack described as code, on Debian VMs capped at 1 vCPU, 2 GB RAM and 8 GB disk behind a single entry point: a Packer HCL2 template with a preseeded Debian 12 install, a Vagrantfile for a reverse proxy, N web nodes and a database VM, idempotent provisioning scripts, Nginx TLS termination with a lab certificate authority generated on the host (never committed), host firewalling, nightly verified database dumps and an end-to-end smoke test. The hosted application itself is not published.

## Vue d'ensemble

Volet infrastructure d'un projet du cycle ingénieur ESEO (13/12/2024 au 29/01/2025), dans une équipe mixte où les étudiants de l'option logiciels écrivaient une application web PHP et un outil d'administration en Java, et au plus deux étudiants de l'option Cloud, Systèmes et Sécurité les hébergeaient. Point de départ : une VM unique avec Apache, PHP, MariaDB et phpMyAdmin. Contraintes :

- Debian, Vagrant et scripts shell (infrastructure en code) ;
- au plus 1 vCPU, 2 Go de RAM et 8 Go de disque par VM, et un accès à tous les services par une adresse unique ;
- base sur sa propre VM dans un réseau privé hôte, sauvegardes permettant de reconstruire la production, reverse proxy capable de répartir la charge et de porter TLS, sécurité et idempotence des scripts.

## Points clés

- **Une seule porte d'entrée** : seul le proxy a des ports redirigés vers l'hôte ; web et base n'écoutent que sur le réseau privé, derrière un pare-feu par VM.
- **TLS moderne** : TLS 1.2 et 1.3, profil « intermediate » de Mozilla, HSTS, autorité de labo générée sur l'hôte, aucune clé versionnée.
- **Répartition sur N serveurs web** : ajouter un nœud revient à changer un chiffre dans `lab.env`.
- **Provisionnement idempotent** : `vagrant provision` remet une VM dans l'état décrit sans rien casser.
- **Sauvegardes vérifiées** : dump nocturne, test d'intégrité, somme SHA-256, rétention de 7 jours, script de restauration.
- **Secrets hors du dépôt** : `lab.env` local, fichiers lisibles par root seul sur les VM.

## Architecture

**Isolation.** Seul le proxy a des ports redirigés vers l'hôte (8080 et 8443). Les serveurs web n'écoutent que sur leur adresse privée et leur pare-feu n'accepte que le proxy ; la base n'écoute que sur son adresse privée et n'accepte que les serveurs web. Chaque serveur web a son propre compte MariaDB, limité à son adresse et aux droits de lecture et d'écriture sur la base de l'application.

**Proxy Nginx.** Terminaison TLS (TLS 1.2 et 1.3, profil « intermediate » de Mozilla, paramètres DH dédiés, pas de tickets de session), redirection HTTP vers HTTPS, HSTS et en-têtes de sécurité usuels, répartition sur les serveurs web (`least_conn`, retrait d'un nœud après trois échecs, nouvelle tentative sur un autre nœud en cas d'erreur 502 ou 503). La liste des serveurs web est générée à partir de `WEB_NODES`.

**Certificats.** Produits sur l'hôte par [`tls/gen-certs.sh`](tls/gen-certs.sh) : une autorité de labo, puis un certificat serveur avec les extensions attendues par les navigateurs (SAN DNS et IP, `serverAuth`, 397 jours). Le dossier `tls/out/` est ignoré par git.

**Secrets.** Les mots de passe des comptes MariaDB viennent de `lab.env`, fichier local ignoré par git, et sont transmis aux scripts par Vagrant. Sur les VM, ils sont rangés dans des fichiers lisibles par root seul (`/root/.backup.cnf`, `/etc/apache2/app-env.conf`) ; la page PHP les lit dans l'environnement.

**Sauvegardes.** Chaque nuit à 2 h, `mysqldump --single-transaction` vers le dossier partagé avec l'hôte, compression, test d'intégrité de l'archive, somme SHA-256, rétention de 7 jours. [`provision/restore.sh`](provision/restore.sh) vérifie la somme puis restaure.

**De l'ISO au labo vérifié :**

![Construction du labo](docs/diagrams/construction.svg)

La box est construite une fois par Packer : installation Debian 12 automatique par preseed, compte `vagrant` selon la convention des box, additions VirtualBox pour le dossier partagé, nettoyage pour une box compacte. Les scripts de provisionnement réécrivent chaque fichier en entier et créent chaque objet SQL « si absent ».

## Stack

| Domaine | Outils |
|---|---|
| Image de base | Packer (HCL2, `virtualbox-iso`, post-processeur Vagrant), preseed Debian 12 |
| VM et provisionnement | Vagrant, VirtualBox, Bash, ufw |
| Web | Nginx (TLS, reverse proxy, répartition), Apache 2.4, PHP 8.2 (PDO MySQL) |
| Données | MariaDB, mysqldump, cron |
| TLS | OpenSSL (autorité de labo, certificat serveur avec SAN) |

## Démarrage rapide

Prérequis : VirtualBox, Vagrant, Packer, OpenSSL ; environ 4 Go de RAM libres pour les quatre VM.

```bash
# 1. Box de base (une fois)
cd packer && packer init . && packer build . && vagrant box add --name lab/debian12 output/debian12.box && cd ..

# 2. Paramètres et certificats
cp lab.env.example lab.env               # remplacer les mots de passe
./tls/gen-certs.sh                       # tls/out/ : autorité de labo et certificat du proxy

# 3. Labo
vagrant up                               # db, web1, web2, proxy
echo "127.0.0.1 app.lab.example" | sudo tee -a /etc/hosts
curl --cacert tls/out/lab-ca.crt https://app.lab.example:8443/

# 4. Contrôles
./tests/smoke.sh
```

Sans Packer, `LAB_BOX=debian/bookworm64 vagrant up` fonctionne aussi, mais cette box n'a pas les additions VirtualBox : le dossier partagé, et donc la sortie des sauvegardes vers l'hôte, demande alors un autre type de partage. Le réseau privé `10.30.0.0/24` (fictif) doit être autorisé dans `/etc/vbox/networks.conf`.

## Structure du dépôt

```
.
├── packer/
│   ├── debian12.pkr.hcl     modèle Packer (box lab/debian12)
│   ├── http/preseed.cfg     installation automatique
│   └── scripts/             base, compte vagrant, additions VirtualBox, nettoyage
├── Vagrantfile              proxy, web1..N, db ; lit lab.env
├── lab.env.example          paramètres et mots de passe à fournir
├── provision/               common, db, web, proxy, backup, restore
├── nginx/                   gabarit du site et paramètres TLS
├── tls/gen-certs.sh         autorité de labo et certificat du proxy (sortie hors dépôt)
├── app/                     page PHP de démonstration et schéma SQL (remplacent l'application)
├── tests/smoke.sh           contrôles de bout en bout depuis l'hôte
└── docs/diagrams/           sources Graphviz et SVG générés
```

## État du projet

- Projet d'origine : les journaux d'installation archivés (20/01/2025) montrent le provisionnement des trois VM sur Debian 12 ; une sauvegarde de la base datée du 03/01/2025 figure dans les archives. Aucune mesure de performance.
- Vérifié sur cette version : scripts par shellcheck, Vagrantfile par `ruby -c`, modèle Packer relu par un analyseur HCL ; script de certificats exécuté réellement (chaîne vérifiée par `openssl verify`, SAN DNS et IP présents).
- Non vérifié : ni `packer build` ni `vagrant up` lancés sur la machine de préparation ; page PHP non passée à `php -l` (pas d'interpréteur PHP). `tests/smoke.sh` couvre cette vérification sur un poste équipé.
- Test de restauration automatique sur une VM jetable : non implémenté.
- Dépôt reconstruit et nettoyé à partir des fichiers du projet (dépôt de l'équipe, cahier des charges, socle de départ). Repris : découpe en VM (web, base, reverse proxy), reverse proxy HTTPS avec autorité locale, sauvegarde `mysqldump` par cron avec rétention de 7 jours, principe d'un modèle Packer avec preseed (fourni avec le socle).
- Réécrit : modèle Packer (du JSON Debian 11 du socle à HCL2 Debian 12, scripts réécrits), tous les scripts de provisionnement (idempotence, pare-feu, comptes par serveur web, secrets hors code), reverse proxy (Nginx au lieu d'Apache `mod_proxy`, répartition sur N serveurs web), génération des certificats (sur l'hôte, hors dépôt, extensions modernes), sauvegarde (vérification, somme, restauration), tests de bout en bout.
- Écarts avec la version d'origine : les scripts ajoutaient une ligne `Listen` à chaque passage et recréaient la base sans vérifier qu'elle existait ; les secrets, dont la phrase de passe de l'autorité de certification, y étaient en clair.
- L'application de l'équipe (site PHP et outil Java écrits par les étudiants de l'option logiciels) n'est pas publiée : une page PHP de démonstration la remplace.

## Mon rôle

Volet infrastructure de l'équipe, mené avec l'autre étudiant de l'option Cloud, Systèmes et Sécurité, à partir du socle de départ :

- trois VM Debian : serveur web (Apache et PHP), serveur de base de données (MariaDB, schéma de l'application chargé au démarrage), reverse proxy ;
- reverse proxy HTTPS (Apache `mod_proxy` à l'époque) avec une autorité de certification locale qui signe le certificat du serveur ;
- sauvegarde quotidienne de la base par `mysqldump`, planifiée par cron, avec rétention de 7 jours ;
- scripts de provisionnement de chaque VM et journalisation des installations.

Reprise seul de l'ensemble pour ce dépôt, avec reconstruction des parties manquantes ou revues (voir [État du projet](#état-du-projet)).

## Licence

Licence MIT pour le code de ce dépôt (voir [LICENSE](LICENSE)). Les marques citées appartiennent à leurs propriétaires.
