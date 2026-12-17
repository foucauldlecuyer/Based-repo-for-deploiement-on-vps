# La gestion du déploiement serveur et l'aspect sécurité de la CI/CD

Préparer le déploiement en y intégrant des tests de sécurité

Source : https://simplonline.co/my-workspace/3bd12ac9-41d9-4139-ad10-34b9c6033316
Démarré le 16 déc. — Durée estimée ≈ 14 h — Travail individuel

## Contexte du projet

Pixelforge est une petite agence web nantaise de 8 personnes, avec trois développeurs et aucune équipe infra : chacun se débrouille.

Yanis, développeur backend, a écrit l'API REST de Maison Lefèvre, un réseau de six librairies qui veut une application de suivi. Jusqu'ici, l'API tournait uniquement sur son laptop. ([Code Source](https://github.com/Materiel-apprentissage/Based-repo-for-deploiement-on-vps))

Lundi matin, Sophie (cheffe de projet) annonce que le client a avancé sa présentation : démo jeudi à 14h devant la direction. Camille (lead dev) lui confie la mission : prendre en main un VPS livré nu chez un hébergeur français, le sécuriser, mettre en place un déploiement automatique depuis GitHub, et ajouter des tests de sécurité de base dans la CI.

Contraintes : deux jours, un petit budget, pas d'outils payants. Yanis connaît SSH et Docker, mais n'a jamais monté un serveur de production de A à Z.

Enjeu : la direction de Maison Lefèvre a subi une attaque de phishing l'an dernier et reste sensible à la sécurité. Si la démo est solide, Pixelforge décroche la phase 2 (app mobile et back-office), soit environ 40 % de son chiffre d'affaires du semestre.

## Modalités pédagogiques

La mission est à réalisée en 2 jours.

Elle se découpe en 4 phases distinctes. Chaque phase devra faire l'objet d'une documentation spécifique.

- **Phase 1**
  - Mission : prise en main d'un VPS ([guide à suivre](https://gist.github.com/jujuck/8c694fc37656e4a29f03101e81c85257))
  - Rendu : RunBook synthétique
- **Phase 2**
  - Mission : déploiement de l'application ([guide à suivre](https://gist.github.com/jujuck/49248cd7879dde43bfe1718c8de54fe2))
  - Rendu : RunBook du déploiement
- **Phase 3**
  - Mission : Automatisation du déploiement ([guide à suivre](https://gist.github.com/jujuck/9e612102e4a1e32e4a96e6288d5b38b6))
  - Rendu : Script deploy.yml du github action + script bash deploy.sh
- **Phase 4**
  - Mission : Automatisation de test de pénétration ([guide à suivre](https://gist.github.com/jujuck/1fabe0af7a716747d68a8dae08c482c4))
  - Rendu : Script pentest.yml + screenshot du passage de test

## Modalités d'évaluation

- La réussite du déploiement automatique
- La réussite de l'automatisation des tests
- La qualité de la documentation fournie (Elle doit permettre à un autre développeur de comprendre et de prendre le relais rapidement)

## Critères de performance

- API REST déployé sur un vps et accessible en ligne
- API REST en déploiement automatique et pentester avant le déploiement (L'échec d'un test bloque le déploiement)

## Ressources

- [Code source Github à Forker](https://github.com/Materiel-apprentissage/Based-repo-for-deploiement-on-vps)

## Livrables (5 à rendre)

- Runbook de config VPS
- Runbook de déploiement
- Scripts de déploiement (yml et sh)
- Scripts de pentest (yml + json)
- Screenshot de la réussite des actions Github

## Compétences visées

- CDA9 — Préparer et exécuter les plans de tests (Niv. 3)
- CDA10 — Préparer et documenter le déploiement d'une application (Niv. 3)
- CDA11 — Contribuer à la mise en production dans une démarche DevOps (Niv. 3)
