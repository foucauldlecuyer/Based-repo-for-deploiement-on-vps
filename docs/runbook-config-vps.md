# Runbook — Configuration et sécurisation du VPS

Phase 1 du brief. Ce runbook permet à un développeur de reprendre l'accès au serveur et de reproduire sa sécurisation.

## Informations d'accès

| Élément | Valeur |
| --- | --- |
| Machine | `vm-34` (VM_ID 134), Ubuntu, sur un hôte Proxmox partagé |
| Utilisateur sudo | `ubuntu` |
| Adresse IP publique | `141.95.126.70` (partagée par toutes les VM de la promo) |
| Port SSH | `2234` (redirigé par l'hôte vers le port 22 de la VM) |
| URL HTTP | http://141.95.126.70:8134 |
| Authentification | clé SSH uniquement, mot de passe désactivé |

Le mot de passe de `ubuntu` n'est pas versionné : il est transmis hors du dépôt.

## 1. Première connexion et mise à jour

```bash
ssh ubuntu@141.95.126.70 -p 2234   # répondre "yes" pour enregistrer l'empreinte du serveur
hostname                               # vérifier qu'on est bien sur le serveur
sudo apt update && sudo apt upgrade
```

## 2. Port SSH : ne pas le modifier

L'hôte Proxmox redirige un port public propre à chaque VM vers le port 22 de la VM. Changer le port dans `/etc/ssh/sshd_config` casserait cette redirection et couperait l'accès.

Sur un VPS classique, on changerait le port 22 : ouvrir le nouveau port dans le pare-feu, redémarrer `ssh`, tester dans un second terminal.

## 3. Connexion par clé SSH

Sur le poste local, réutiliser une paire de clés existante (sinon `ssh-keygen -t ed25519 -C "<email>"` avec passphrase). La clé privée ne quitte jamais le poste.

```bash
ssh-copy-id -i ~/.ssh/<cle>.pub -p 2234 ubuntu@141.95.126.70
ssh -p 2234 ubuntu@141.95.126.70    # ne doit plus demander le mot de passe du serveur
```

Raccourci dans `~/.ssh/config` du poste local :

```
Host brief-server
    HostName 141.95.126.70
    User ubuntu
    Port 2234
    IdentityFile ~/.ssh/<cle>
```

Connexion : `ssh brief-server`.

## 4. Désactivation de la connexion par mot de passe

À faire uniquement si la connexion par clé fonctionne, en gardant la session ouverte.

```bash
sudo nano /etc/ssh/sshd_config                  # PasswordAuthentication no
sudo sshd -T | grep -i passwordauthentication   # attendu : passwordauthentication no
sudo sshd -t                                    # vérifie la syntaxe
sudo systemctl restart ssh
```

Les fichiers de `/etc/ssh/sshd_config.d/` (ex. `50-cloud-init.conf`) peuvent réactiver le mot de passe : la commande `sshd -T` affiche la valeur réellement appliquée.

Contrôle depuis un second terminal :

```bash
ssh brief-server                                                      # OK avec la clé
ssh -o PubkeyAuthentication=no -p 2234 ubuntu@141.95.126.70       # attendu : Permission denied (publickey)
```

## 5. fail2ban

```bash
sudo apt install fail2ban
sudo nano /etc/fail2ban/jail.local
```

```ini
[sshd]
enabled = true
maxretry = 5
findtime = 10m
bantime = 1h
```

Une IP qui échoue 5 fois en 10 minutes est bannie 1 heure.

```bash
sudo systemctl restart fail2ban
sudo fail2ban-client status sshd
```

Point de vigilance : les connexions passent par l'hôte. Si `/var/log/auth.log` montrait l'IP de l'hôte pour toutes les connexions, fail2ban bannirait l'hôte et bloquerait tout le monde.

```bash
sudo tail -n 20 /var/log/auth.log
```

Vérifié le 16/12 : les journaux affichent les vraies IP des clients (connexions acceptées et tentatives `Invalid user`). fail2ban peut rester actif.

## Dépannage

| Symptôme | Cause probable | Action |
| --- | --- | --- |
| `Permission denied (publickey)` avec la clé | droits trop ouverts | sur le serveur : `chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys` |
| Mot de passe encore accepté | surcharge dans `sshd_config.d/` | `sudo sshd -T \| grep -i passwordauth`, corriger le fichier en cause |
| Connexion refusée après échecs répétés | IP bannie par fail2ban | depuis une autre session : `sudo fail2ban-client set sshd unbanip <IP>` |
| Avertissement d'empreinte modifiée | serveur réinstallé ou usurpation | vérifier avec la formatrice avant `ssh-keygen -R` |
