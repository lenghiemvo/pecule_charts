# Chart Helm Pécule

Équivalent Kubernetes du `docker-compose.yml` : appli (`ghcr.io/enki-engineer/pecule`) + MariaDB 11.8.

## Installation

```bash
helm install pecule ./charts/pecule -n pecule --create-namespace \
  --set ingress.enabled=true \
  --set ingress.className=nginx \
  --set 'ingress.hosts[0].host=pecule.exemple.fr' \
  --set 'ingress.hosts[0].paths[0].path=/' \
  --set 'ingress.tls[0].secretName=pecule-tls' \
  --set 'ingress.tls[0].hosts[0]=pecule.exemple.fr'
```

Les instructions de fin d'installation (`NOTES.txt`) donnent le lien de premier démarrage.
Mise à jour : `helm upgrade pecule ./charts/pecule -n pecule --set image.tag=1.35.0` (le serveur sauvegarde la base avant migration).

## Correspondance compose → chart

| compose | chart |
|---|---|
| service `reglages` (tire les secrets) | `templates/secret.yaml` (aléatoire + conservation via `lookup`) ; le serveur lit déjà ses secrets dans l'environnement (`.env` / variables) |
| `pecule` | `Deployment` (1 réplique, `Recreate`) + `Service` + `Ingress` |
| `base` (MariaDB) | `StatefulSet` + Service headless ; `database.enabled=false` + `externalDatabase.url` pour une base externe |
| `caddy` / profil `https` | remplacé par l'Ingress + cert-manager |
| `PECULE_PORT` / `PECULE_BIND` | sans objet (Service) |
| `APP_URL`, `TRUST_PROXY`, `SYNC_INTERVAL_MINUTES`… | `config.*` ; autres variables : `config.extra` |
| `FINTA_API_KEY`, `AI_FOUNDRY_API_KEY`, `COINSTATS_API_KEY`… | `secrets.extra` |
| volume `pecule-sauvegardes` | PVC `persistence.*` |
| `no-new-privileges`, `cap_drop: ALL` | `securityContext` |

## Points d'attention

- `APP_URL` doit être l'adresse exacte du navigateur (clé d'accès en https sur nom de domaine). Déduite de l'Ingress, sinon `config.appUrl`.
- Secrets : en GitOps (`helm template`, Argo CD), `lookup` ne voit pas le cluster ; fixer `secrets.*` ou fournir `secrets.existingSecret` (clés `API_TOKEN`, `SETUP_CODE`, `SYNC_TOKEN`, `SECRET_KEY`, `DATABASE_URL`, + `DB_PASSWORD`, `DB_ROOT_PASSWORD` si base interne).
- `SECRET_KEY` chiffre des clés en base : la sauvegarder, ne jamais la changer.
- `podSecurityContext.fsGroup` (1000) : à ajuster selon l'UID du compte serveur de l'image.
- Mode démo (`DEMO_DATABASE_URL`) : non provisionné par le chart (le compose crée la base démo via un SQL d'init) ; à fournir via `secrets.extra` avec une base créée à part.

## Base de données (MariaDB)

Pécule ne gère que MySQL/MariaDB, pas PostgreSQL : le chart déploie son propre serveur (`database.enabled=true`).

| Élément | Détail |
|---|---|
| Workload | `StatefulSet` `<release>-db`, MariaDB 11.8, PVC `database.persistence.size` (10 Gi) |
| Service | headless `<release>-db:3306` ; `DATABASE_URL` est construit par le chart |
| Compte | `pecule` sur la base `pecule` ; `root` limité à `localhost` (`MARIADB_ROOT_HOST`), comme le compose |
| Démo | base `pecule_demo` + utilisateur dédié, créés à l'initialisation du volume (`database.demo.enabled`) ; sur un volume existant, à créer à la main |
| Config | `database.extraConfig` (utf8mb4) + `max_allowed_packet` dans `/etc/mysql/conf.d/` |
| Sauvegarde | `database.backup.enabled=true` : CronJob `mariadb-dump` quotidien vers un PVC dédié, rétention `retentionDays` |
| Réseau | `database.networkPolicy.enabled=true` : 3306 réservé à l'appli et au job de sauvegarde (CNI compatible NetworkPolicy requis) |
| Externe | `database.enabled=false` + `externalDatabase.url` (MariaDB/MySQL uniquement) |

Les mots de passe ne servent qu'à la création du volume : les changer ensuite dans le Secret ne modifie pas la base existante.

## Releases creation

### empty branch creation

```bash
git switch --orphan gh-pages && git commit --allow-empty -m "init gh-pages" && git push origin gh-pages && git switch main
```

### github configuration

    `Settings → General` : Rendre le repo Public
    `Settings → Pages` : choisir la source « Deploy from a branch », branche gh-pages, dossier / (root)
    `Settings → Actions → General → Workflow permissions` : activer « Read and write permissions »