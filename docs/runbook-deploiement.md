# Runbook — Déploiement de l'API sur le VPS

Phase 2 du brief. Ce runbook décrit le déploiement manuel de l'API Books sur `vm-34`. Il sert de base au script `deploy.sh` de la phase 3.

Prérequis : le serveur est configuré selon [runbook-config-vps.md](./runbook-config-vps.md) (accès `ssh brief-server` par clé).

## Architecture

```
Internet ──HTTP──▶ 141.95.126.70:8134 (hôte Proxmox)
                        │ redirection vers le port 80 de la VM
                        ▼
                  Nginx de la VM ──▶ 127.0.0.1:7700
                                          │
                 ┌── docker compose ──────┼───────────────┐
                 │                  nginx (container)     │
                 │                        │               │
                 │                      api (Node) ───▶ db (PostgreSQL, volume pgdata)
                 │                                        │
                 │        adminer (127.0.0.1:8080) ───────┘
                 └────────────────────────────────────────┘
```

| Élément | Valeur |
| --- | --- |
| URL publique | http://141.95.126.70:8134 |
| Dossier de l'application | `~/apps/Based-repo-for-deploiement-on-vps` |
| Dépôt | https://github.com/foucauldlecuyer/Based-repo-for-deploiement-on-vps (public) |
| Comptes de test | `admin@example.com` (admin), `user@example.com` (utilisateur) |

### Écarts avec le guide

| Guide | Ce serveur | Raison |
| --- | --- | --- |
| Nginx de l'hôte avec certificat SSL | Nginx installé sur la VM, HTTP seul | pas de nom de domaine, donc pas de certificat possible |
| Accès par nom de domaine | Accès par IP et port `8134` | l'hôte Proxmox redirige `8134` vers le port 80 de la VM |

Sur un VPS avec domaine, on ajouterait le HTTPS avec `sudo certbot --nginx -d <domaine>`.

## 1. Préparer le serveur

```bash
ssh brief-server
git --version && free -h
```

### Swap

La VM a 1,9 Go de RAM et aucun swap. On ajoute 2 Go de swap pour que le build Docker ne soit pas tué faute de mémoire.

```bash
sudo fallocate -l 2G /swapfile && sudo chmod 600 /swapfile
sudo mkswap /swapfile && sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab   # swap conservé au redémarrage
free -h                                                     # attendu : Swap 2.0Gi
```

### Docker

Installation depuis le dépôt officiel : https://docs.docker.com/engine/install/ubuntu/

```bash
sudo apt install -y ca-certificates curl && sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable" | sudo tee /etc/apt/sources.list.d/docker.list
sudo apt update && sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

Exécution sans `sudo` (https://docs.docker.com/engine/install/linux-postinstall/) : le script de déploiement lancera `docker compose` sans mot de passe.

```bash
sudo usermod -aG docker ubuntu
exit                                       # le groupe s'applique à la connexion suivante
ssh brief-server
docker --version && docker compose version && docker ps
```

Le groupe `docker` donne des droits équivalents à root sur la machine : c'est le prix d'un déploiement sans `sudo`.

### Nginx

```bash
sudo apt install -y nginx
```

## 2. Récupérer le code

Le dépôt est public : on clone en HTTPS. La VM n'a pas de clé SSH connue de GitHub, et la clé personnelle du développeur ne doit pas être copiée sur le serveur.

```bash
mkdir -p ~/apps && cd ~/apps
git clone https://github.com/foucauldlecuyer/Based-repo-for-deploiement-on-vps.git
cd Based-repo-for-deploiement-on-vps
```

Si le dépôt devient privé, il faudra une deploy key : une clé générée sur la VM et ajoutée au dépôt en lecture seule.

## 3. Créer le `.env` de production

```bash
cp .env.example .env
openssl rand -hex 32      # à lancer une fois par valeur
nano .env
```

Remplacer les 4 valeurs d'exemple : `DB_PASSWORD`, `JWT_SECRET`, `SEED_ADMIN_PASSWORD`, `SEED_USER_PASSWORD`. Contrôle sans afficher les secrets :

```bash
grep -cE "change-me|Passw0rd" .env       # attendu : 0
```

Le `.env` n'est jamais commité (`.gitignore`, `.dockerignore`). Ses valeurs sont transmises hors du dépôt.

Points d'attention :

- `DB_PASSWORD` est enregistré par PostgreSQL au premier démarrage du volume `pgdata`. Le changer ensuite impose de recréer le volume, donc de perdre les données.
- Changer `SEED_ADMIN_PASSWORD` ou `SEED_USER_PASSWORD` ne modifie pas un compte qui existe déjà : le seed ne crée que les comptes absents.

## 4. Lancer les containers

```bash
docker compose up -d --build
docker compose ps
docker compose logs api
```

Logs attendus au premier démarrage : `Seed : utilisateur admin@example.com créé`, `Seed : utilisateur user@example.com créé`, `Seed terminé`, puis `API démarrée sur http://localhost:3000`.

Test depuis le serveur :

```bash
curl -s http://127.0.0.1:7700/categories        # liste des catégories
```

## 5. Brancher le Nginx de la VM

```bash
sudo nano /etc/nginx/sites-available/default
```

Dans le bloc `server { listen 80 default_server; ... }`, remplacer le bloc `location /` par :

```nginx
location / {
        proxy_pass http://127.0.0.1:7700;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
}
```

```bash
sudo nginx -t && sudo systemctl reload nginx
```

## 6. Vérifier

### Depuis Internet

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://141.95.126.70:8134/categories   # attendu : 200
curl -s -o /dev/null -w '%{http_code}\n' http://141.95.126.70:8134/books        # attendu : 401
```

### Avec Postman

Environnement `VPS` :

| Variable | Valeur | Type |
| --- | --- | --- |
| `baseUrl` | `http://141.95.126.70:8134` | default |
| `userPassword` | `SEED_USER_PASSWORD` de production | secret |
| `adminPassword` | `SEED_ADMIN_PASSWORD` de production | secret |

`POST {{baseUrl}}/auth/login`, body JSON `{ "email": "user@example.com", "password": "{{userPassword}}" }`, script Post-response :

```js
pm.test("login 200", () => pm.response.to.have.status(200));
pm.environment.set("token", pm.response.json().token);
```

Contrôle des droits :

| Requête | Jeton | Attendu |
| --- | --- | --- |
| `GET /categories` | aucun | 200 |
| `GET /books` | aucun | 401 |
| `GET /books` | utilisateur | 200, livres avec leur catégorie |
| `POST /books` | utilisateur | 403 |
| `POST /books` | admin | 201 |

L'environnement `VPS` n'est pas exporté dans le dépôt : il contient les mots de passe.

### Base de données avec Adminer

Adminer n'écoute que sur `127.0.0.1:8080` de la VM. On y accède par un tunnel SSH depuis le poste local :

```bash
ssh -L 8081:127.0.0.1:8080 brief-server
```

Puis http://localhost:8081, tant que la session SSH reste ouverte.

| Champ | Valeur |
| --- | --- |
| Système | PostgreSQL |
| Serveur | `db` (nom du service Docker Compose) |
| Utilisateur | `postgres` |
| Mot de passe | `DB_PASSWORD` du `.env` de la VM |
| Base | `app` |

Tables à contrôler : `users` (mots de passe hachés en argon2), `categories`, `books`, `migrations`.

Le port local `8081` évite un conflit : si le `docker compose` local tourne, son Adminer occupe déjà `127.0.0.1:8080` sur le poste, et `localhost:8080` afficherait la base locale.

## 7. Redéployer une nouvelle version

```bash
cd ~/apps/Based-repo-for-deploiement-on-vps
git pull
docker compose up -d --build
docker compose ps && docker compose logs --tail 20 api
```

Le volume `pgdata` est conservé. Les migrations en attente sont jouées au démarrage de `api`. Ces commandes sont celles que `deploy.sh` automatise en phase 3.

## Après un redémarrage de la VM

Le service Docker redémarre avec la VM, mais `docker-compose.yml` ne définit aucune règle `restart:` : les containers restent arrêtés et l'API est hors ligne.

```bash
cd ~/apps/Based-repo-for-deploiement-on-vps && docker compose up -d
```

Amélioration proposée : ajouter `restart: unless-stopped` à chaque service.

## Commandes à ne pas lancer en production

| Commande | Effet |
| --- | --- |
| `docker compose down -v` | supprime le volume `pgdata` : toutes les données sont perdues |
| `sudo docker compose ...` | masque un problème de droits que le déploiement automatique rencontrera |

## Dépannage

| Symptôme | Cause probable | Action |
| --- | --- | --- |
| `permission denied ... docker.sock` | `ubuntu` absent du groupe `docker` | `sudo usermod -aG docker ubuntu`, puis se reconnecter |
| `git clone` : `Permission denied (publickey)` | clonage en SSH sans clé GitHub sur la VM | cloner en HTTPS |
| Compose s'arrête sur `Copie .env.example vers .env` | variable absente du `.env` | créer ou compléter le `.env` |
| Build Docker tué ou très lent | mémoire insuffisante | vérifier le swap avec `free -h` |
| `502 Bad Gateway` sur l'URL publique | containers arrêtés | `docker compose ps`, puis `docker compose up -d` |
| `nginx -t` en erreur | faute de syntaxe dans `default` | corriger le fichier avant tout `reload` |

## Questions de compréhension

1. **Pourquoi le port `7700` est-il publié sur `127.0.0.1` et pas sur `0.0.0.0` ?**
   Avec `127.0.0.1`, le port 7700 n'est joignable que depuis la VM elle-même : toute requête venant d'Internet passe obligatoirement par le Nginx de la VM, qui est le point de contrôle. Avec `0.0.0.0`, le port 7700 serait ouvert sur le réseau et on pourrait atteindre l'application en contournant ce Nginx. Docker écrit ses propres règles de pare-feu : `ufw` ne protégerait pas ce port.

2. **Où sont stockées les données de PostgreSQL ? Que se passe-t-il avec `docker compose down -v` ?**
   Les données sont stockées sur la VM dans le volume nommé `pgdata`, géré par Docker et indépendant du container : elles survivent à la suppression ou à la reconstruction du container. `docker compose down -v` supprime les volumes, donc toutes les données sont perdues. Au redémarrage, la base repart vide, puis les migrations et le seed la recréent.

3. **Si on redémarre `api`, le seed recrée-t-il les utilisateurs ?**
   Non. Le seed est relancé à chaque démarrage, mais il est idempotent : il vérifie si chaque utilisateur existe et ne crée que ceux qui manquent. Pas de doublon. Conséquence : changer `SEED_ADMIN_PASSWORD` dans le `.env` ne modifie pas un compte qui existe déjà.

4. **Pourquoi les migrations plutôt que `synchronize: true` en production ?**
   Les migrations versionnent les évolutions de la base. `synchronize` aligne le schéma sur les entités automatiquement et peut supprimer une colonne et ses données sans prévenir ni retour en arrière. Les migrations sont des fichiers versionnés dans Git, rejoués dans le même ordre partout, et la table `migrations` garde la trace de celles déjà jouées.

5. **Pourquoi `.env` n'est-il pas dans Git ? Comment l'application le reçoit-elle ?**
   Le `.env` contient les secrets. Le dépôt est public : versionner le `.env` rendrait les secrets accessibles à tout Internet, et un secret commité reste dans l'historique Git même après suppression. Docker Compose lit le `.env` du dossier, remplace les `${...}` de `docker-compose.yml`, puis transmet les valeurs au container par `environment:`. L'API les lit dans `process.env`. Si une variable manque, Compose refuse de démarrer avec le message `Copie .env.example vers .env`.
