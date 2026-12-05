# Segmentation de clientèle : règles d'association et clustering 🛒

Analyse en **R** de **2 000 paniers** d'un magasin alimentaire (18 articles) et du profil des clients (âge, genre, revenus, situation familiale).
Objectif : comprendre **quels produits sont achetés ensemble**, **qui achète quoi**, et découper la clientèle en **segments** exploitables pour le marketing.

![Profil des segments](figures/04_profil_segments.png)

## 🛠️ Méthodes

- **Nettoyage** : détection de valeurs aberrantes non signalées (20 âges impossibles entre 266 et 991 ans, 30 genres codés « - ») ; classes d'âge et de revenus par **tertiles** (groupes de même taille).
- **Itemsets fréquents et règles d'association** avec l'algorithme **Apriori** (`arules`) : support ≥ 10 % pour les itemsets ; support ≥ 5 %, confiance ≥ 30 % et **lift > 1** pour les règles.
- **Règles par profil client** : règles de la forme *{profil} ⇒ {article}* pour le genre, l'âge et les revenus.
- **Paniers à forte valeur** : articles dominants dans les 10 % de paniers les plus chers.
- **Clustering** des clients sur leurs seuls achats : distance de **Jaccard** et algorithme **PAM** (k-médoïdes), nombre de segments choisi par la **silhouette**.
- **Caractérisation** des segments par leurs articles phares et leur profil socio-démographique.

## ✅ Résultats

**Associations de produits.** 34 itemsets fréquents et 103 règles avec un lift > 1. Les associations les plus fortes concernent les **produits bio** : un client qui achète des fruits, des légumes et du poisson bio achète aussi de la **viande bio dans 78 % des cas** (lift 3,7).

![Lift entre paires](figures/02_lift_paires.png)

**Profils clients.**

| Profil | Articles sur-représentés (lift) |
|---|---|
| Jeunes (18-35 ans) | Pâtes (2,1), soda (2,1), sauce tomate (2,1) |
| 35-53 ans | Lait (1,9), jambon (1,8), purée (1,8) |
| Seniors (53-80 ans) | Yaourt (2,3), pommes (2,3), poisson (2,3) |
| Revenus élevés (> 48 000) | Légumes bio (2,2), poisson bio (2,1), fruits bio (2,1) |
| Hommes / Femmes | Soda, pâtes / Poulet, haricots, salade (lift ≈ 1,5) |

**Paniers les plus chers (10 %).** Poisson (61 %), salade (61 %), yaourt (58 %) et pommes (54 %) y sont **environ deux fois plus fréquents** que dans l'ensemble des paniers.

**5 segments de clientèle** (silhouette maximale = 0,32 pour k = 5) :

| Segment | Effectif | Articles phares | Profil type |
|---|---|---|---|
| 1. **Bio aisés** | 271 | Légumes, viande, poisson, fruits bio | 49 ans, revenus médians 176 000 |
| 2. **Familles** | 457 | Lait, purée, céréales, jambon | 44 ans, 2,4 enfants en moyenne |
| 3. **Jeunes, petit budget** | 477 | Pâtes, sauce tomate, soda | 24 ans, célibataires, revenus médians 24 000 |
| 4. **Cuisine maison** | 322 | Haricots, poulet, salade | 38 ans, célibataires |
| 5. **Seniors** | 473 | Yaourt, pommes, poisson, salade | 72 ans, panier moyen le plus élevé (37) |

| Choix du nombre de segments | Profil socio-démographique |
|---|---|
| ![Silhouette](figures/03_silhouette.png) | ![Socio](figures/05_profil_socio_segments.png) |

**Pistes marketing** : offres groupées sur les produits bio (segment 1), promotions « petit-déjeuner » pour les familles (segment 2), packs pâtes + sauce + soda pour les jeunes (segment 3), fidélisation des seniors qui ont les paniers les plus élevés (segment 5).

## ▶️ Reproduire l'analyse

```r
install.packages(c("arules", "cluster"))
source("segmentation_clientele.R")   # données attendues dans data/clients.csv
```

*Les données ont été fournies dans le cadre du cours et ne sont pas publiées ici.* Exécution : quelques secondes.

## 📁 Structure

```
├── segmentation_clientele.R   # script complet
├── figures/                   # fréquences, lifts, silhouette, profils des segments
└── resultats/                 # règles d'association, règles par profil, segments
```

## 👤 Auteur

**Islahoudine Ahamada** — Master Mathématiques appliquées, Université Côte d'Azur
[LinkedIn](https://www.linkedin.com/in/ahamada-islahoudine-979ab328a/)

*Projet d'analyse de données (Gestion de la relation clients), Université Côte d'Azur.*
