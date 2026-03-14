# MD REAL ESTATE
Job agent immo réalisé pour Matloze Devloppement

🔹**Création Dynamique** : Les agents peuvent créer des propriétés directement en jeu avec placement précis de l'entrée.
🔹**+100 Meubles Disponibles** : Aménagez vos intérieurs avec 9 catégories (Assises, Tables, Chambre, Électronique, Cuisine, Loisirs, Décoration, Jardin, Éclairage).
🔹**Système de Vente & Location** : Support complet pour l'achat direct ou la location avec gestion automatique des loyers.
🔹**Gestion Immobilière** : Menu complet pour gérer les clés, changer les serrures, et administrer les propriétés.

---

## 🔹 FONCTIONNALITÉS CLÉS

### 🛠️ Placement & Aménagement
- **Prévisualisation fantôme** en temps réel pour le mobilier.
- **Rotation à la molette** + ajustement de la **hauteur** (Touches A/W).
- **Sauvegarde persistante** en base de données de chaque meuble placé.

### 📝 Contrats & Transactions
- **Système de contrats physiques** à signer pour valider les ventes.
- **Répartition automatique** des commissions pour l'agent et la société.
- **Catalogues clients** interactifs pour consulter les biens disponibles.

### 🔐 Sécurité & Accès
- **Gestion des clés physiques** via `ox_inventory`.
- **Changement de serrure** dynamique (invalide les anciennes clés).
- **Système de visites guidées** avec accès temporaire et GPS automatique.

### 👔 Administration (Boss Menu)
- **Gestion du personnel** (recrutement, promotion, licenciement).
- **Gestion financière** de la société (dépôts, retraits).
- **Logs complets** de toutes les actions de l'agence.

---

## 🛠️ INSTALLATION DÉTAILLÉE

### 1. Pré-requis
Assurez-vous d'avoir les dépendances suivantes installées et à jour :
- [es_extended](https://github.com/esx-framework/esx-framework)
- [ox_inventory](https://github.com/overextended/ox_inventory)
- [oxmysql](https://github.com/overextended/oxmysql)
- [esx_society](https://github.com/esx-framework/esx_society)
- [esx_addonaccount](https://github.com/esx-framework/esx_addonaccount)

### 2. Installation des fichiers
1. Téléchargez le dossier `md_realestate`.
2. Placez-le dans le dossier `resources` de votre serveur.

### 3. Base de données
- Importez le fichier `md_realestate.sql` dans votre base de données MySQL.

### 4. Configuration de l'Inventaire (ox_inventory)
Ajoutez les items suivants dans votre `data/items.lua` de `ox_inventory` :

```lua
['cle_logement'] = {
    label = 'Clé de logement',
    weight = 10,
    stack = false,
    close = true,
    description = 'Une clé permettant d\'accéder à une propriété.'
},
['realestate_contract'] = {
    label = 'Contrat de vente',
    weight = 50,
    stack = false,
    close = true,
    description = 'Un contrat officiel pour l\'achat ou la location d\'un bien.'
}
```

### 5. Configuration du Script
Ouvrez `config.lua` et adaptez les options selon vos besoins :
- `Config.JobName` : Nom technique du métier (ex: `agentimmo`).
- `Config.Debug` : Mettez sur `true` pour voir les logs d'installation/erreurs.
- `Config.SocietyName` : Compte société (ex: `society_agentimmo`).

### 6. Lancement
Ajoutez cette ligne à votre `server.cfg` :
```cfg
ensure md_realestate
```

---

## 💬 SUPPORT & COMMUNAUTÉ
Besoin d'aide ? Rejoignez-nous sur Discord pour toute question ou mise à jour !

🎮 **Discord Matloze Devloppement** : [https://discord.gg/a8tPXf86bs](https://discord.gg/a8tPXf86bs)

---

## 📌 CRÉDITS
- **Auteur** : Matloze
- **Équipe** : Matloze Devloppement
- **Version** : 2.0.0

