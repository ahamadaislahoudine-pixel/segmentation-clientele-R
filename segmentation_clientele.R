################################################################################
# Segmentation de clientèle : règles d'association et clustering
#
# Auteur : Islahoudine Ahamada
# Projet d'analyse de données - Université Côte d'Azur
#
# Données : 2 000 paniers d'un magasin alimentaire (18 articles codés 0/1)
#           + profil du client (âge, genre, revenus, statut marital, enfants)
#           + montant du panier.
#
# Utilisation : placer le fichier de données dans data/clients.csv
#               puis lancer le script depuis le dossier du projet.
################################################################################

suppressPackageStartupMessages({
  library(arules)    # itemsets fréquents et règles d'association (Apriori)
  library(cluster)   # PAM et silhouette
})

set.seed(2026)
dir.create("figures", showWarnings = FALSE)
dir.create("resultats", showWarnings = FALSE)

sauver_png <- function(nom, code, largeur = 1100, hauteur = 750) {
  png(file.path("figures", nom), width = largeur, height = hauteur, res = 120)
  on.exit(dev.off())
  code
}

# ---- 1. Chargement et nettoyage --------------------------------------------------

clients <- read.csv("data/clients.csv", check.names = FALSE, encoding = "UTF-8")
clients$ID <- NULL                                   # identifiant non informatif
articles <- colnames(clients)[7:24]

# Valeurs aberrantes et manquantes non codées NA :
#  - 20 âges impossibles (entre 266 et 991 ans)
#  - 30 genres codés "-"
cat("Âges > 100 :", sum(clients$Age > 100), "| genres '-' :", sum(clients$Genre == "-"), "\n")
clients$Age[clients$Age > 100] <- NA
clients$Genre[clients$Genre == "-"] <- NA

# Classes d'âge et de revenus par tertiles (effectifs équilibrés ; un découpage
# en intervalles de même largeur donnerait des classes presque vides)
tertiles <- function(x, noms) cut(x, quantile(x, 0:3 / 3, na.rm = TRUE),
                                  labels = noms, include.lowest = TRUE)
clients$Age_cat <- tertiles(clients$Age, c("Jeune", "Moyen", "Senior"))
clients$Revenus_cat <- tertiles(clients$Revenus, c("Faibles", "Moyens", "Eleves"))
print(table(clients$Age_cat)); print(table(clients$Revenus_cat))

achats <- as.matrix(clients[articles]) == 1
paniers <- as(achats, "transactions")

sauver_png("01_frequence_articles.png", {
  par(mar = c(5, 9, 3, 1))
  f <- sort(colMeans(achats))
  barplot(100 * f, horiz = TRUE, las = 1, col = "steelblue",
          xlab = "% des paniers contenant l'article", main = "Fréquence d'achat des articles")
})

# ---- 2. Itemsets fréquents (support >= 10 %) ----------------------------------------

itemsets <- apriori(paniers, parameter = list(supp = 0.10, minlen = 2,
                    target = "frequent itemsets"), control = list(verbose = FALSE))
itemsets <- sort(itemsets, by = "support")
cat("\nItemsets fréquents :", length(itemsets), "\n")
inspect(head(itemsets, 10))

# Matrice des lifts entre paires d'articles : lift > 1 = achetés ensemble plus
# souvent que par hasard
p <- colMeans(achats)
lift_paires <- crossprod(achats) / nrow(achats) / outer(p, p)
diag(lift_paires) <- NA
ordre <- hclust(as.dist(1 / pmax(lift_paires, 0.01)))$order
sauver_png("02_lift_paires.png", {
  par(mar = c(8, 8, 3, 2))
  L <- lift_paires[ordre, ordre]
  # bleu = associés moins que par hasard, blanc = indépendance (lift = 1), rouge = associés
  breaks <- c(seq(0, 1, length.out = 11), seq(1, 2.5, length.out = 11)[-1])
  couleurs <- colorRampPalette(c("#2166AC", "white", "#B2182B"))(length(breaks) - 1)
  image(1:18, 1:18, pmin(L, 2.5), col = couleurs, breaks = breaks, axes = FALSE,
        xlab = "", ylab = "", main = "Lift entre paires d'articles (rouge = achetés ensemble)")
  axis(1, 1:18, rownames(L), las = 2, cex.axis = .8)
  axis(2, 1:18, rownames(L), las = 1, cex.axis = .8)
  text(rep(1:18, 18), rep(1:18, each = 18), ifelse(is.na(L), "", sprintf("%.1f", L)), cex = .55)
}, largeur = 1100, hauteur = 1050)

# ---- 3. Règles d'association (support >= 5 %, confiance >= 30 %, lift > 1) -------

regles <- apriori(paniers, parameter = list(supp = 0.05, conf = 0.30),
                  control = list(verbose = FALSE))
regles <- sort(subset(regles, lift > 1), by = "lift")
cat("\nRègles retenues :", length(regles), "\n")
inspect(head(regles, 10))
write(regles, "resultats/regles_association.csv", sep = ",", row.names = FALSE)

# ---- 4. Règles par profil client -----------------------------------------------------
# Le profil est imposé à gauche (lhs) et seuls des articles peuvent être à droite
# (default = "rhs"), sinon Apriori renvoie aussi des règles sans le profil.

items_oui <- as.data.frame(lapply(clients[articles], function(x) factor(ifelse(x == 1, "Oui", NA))))
profil <- as(cbind(items_oui, Genre = factor(clients$Genre),
                   Age = clients$Age_cat, Revenus = clients$Revenus_cat), "transactions")

profils <- c("Genre=Homme", "Genre=Femme", paste0("Age=", levels(clients$Age_cat)),
             paste0("Revenus=", levels(clients$Revenus_cat)))
regles_profil <- do.call(rbind, lapply(profils, function(pr) {
  r <- apriori(profil, parameter = list(supp = 0.05, conf = 0.30, minlen = 2),
               appearance = list(lhs = pr, default = "rhs"), control = list(verbose = FALSE))
  r <- head(sort(subset(r, lift > 1.2 & rhs %pin% "=Oui"), by = "lift"), 3)
  if (length(r) == 0) return(NULL)
  data.frame(profil = pr, article = sub("=Oui", "", labels(rhs(r))),
             confiance = round(quality(r)$confidence, 2), lift = round(quality(r)$lift, 2))
}))
regles_profil$article <- gsub("[{}]", "", regles_profil$article)
print(regles_profil, row.names = FALSE)
write.csv(regles_profil, "resultats/regles_par_profil.csv", row.names = FALSE)

# ---- 5. Les 10 % de paniers les plus chers -----------------------------------------

chers <- clients$Montant >= quantile(clients$Montant, 0.90)
top <- data.frame(
  article = articles,
  pct_paniers_chers = round(100 * colMeans(achats[chers, ]), 1),
  pct_tous_paniers = round(100 * colMeans(achats), 1)
)
top$rapport <- round(top$pct_paniers_chers / top$pct_tous_paniers, 2)
top <- head(top[order(-top$pct_paniers_chers), ], 4)
print(top, row.names = FALSE)
write.csv(top, "resultats/top4_paniers_chers.csv", row.names = FALSE)

# ---- 6. Clustering des clients sur leurs achats (PAM, distance de Jaccard) -------

distance <- dist(achats, method = "binary")            # distance de Jaccard
k_grille <- 2:8
silhouettes <- sapply(k_grille, function(k) mean(silhouette(pam(distance, k, diss = TRUE))[, 3]))
k_opt <- k_grille[which.max(silhouettes)]
cat("\nNombre de segments retenu :", k_opt, "(silhouette =", round(max(silhouettes), 3), ")\n")

sauver_png("03_silhouette.png", {
  plot(k_grille, silhouettes, type = "b", pch = 16, col = "steelblue",
       xlab = "Nombre de segments k", ylab = "Silhouette moyenne", main = "Choix du nombre de segments")
  abline(v = k_opt, col = "red", lty = 2, lwd = 2)
})

clients$Segment <- pam(distance, k_opt, diss = TRUE)$clustering

# ---- 7. Caractérisation des segments -----------------------------------------------

profil_achats <- aggregate(achats * 100, list(Segment = clients$Segment), mean)
sauver_png("04_profil_segments.png", {
  par(mar = c(8, 6, 3, 2))
  M <- t(as.matrix(profil_achats[, -1]))
  image(1:nrow(M), 1:ncol(M), M, col = hcl.colors(20, "Blues", rev = TRUE),
        axes = FALSE, xlab = "", ylab = "", main = "Taux d'achat (%) par segment")
  axis(1, 1:nrow(M), rownames(M), las = 2, cex.axis = .8)
  axis(2, 1:ncol(M), paste("Segment", 1:ncol(M)), las = 1, cex.axis = .9)
  text(rep(1:nrow(M), ncol(M)), rep(1:ncol(M), each = nrow(M)), round(M), cex = .7,
       col = ifelse(M > 50, "white", "black"))
}, largeur = 1400, hauteur = 650)

mode <- function(x) names(which.max(table(x)))
segments <- do.call(rbind, lapply(sort(unique(clients$Segment)), function(s) {
  g <- clients[clients$Segment == s, ]
  a <- colMeans(achats[clients$Segment == s, ])
  data.frame(
    segment = s, effectif = nrow(g),
    articles_phares = paste(names(sort(a, decreasing = TRUE))[1:4], collapse = ", "),
    age_median = median(g$Age, na.rm = TRUE),
    revenus_median = round(median(g$Revenus)),
    enfants_moyen = round(mean(g$Nb_enfants), 1),
    montant_moyen = round(mean(g$Montant), 1),
    genre_majoritaire = mode(g$Genre),
    statut_majoritaire = mode(g$Statut_marital)
  )
}))
print(segments, row.names = FALSE)
write.csv(segments, "resultats/segments.csv", row.names = FALSE)

sauver_png("05_profil_socio_segments.png", {
  par(mfrow = c(1, 3))
  boxplot(Age ~ Segment, clients, col = "lightblue", main = "Âge", xlab = "Segment")
  boxplot(Revenus / 1000 ~ Segment, clients, col = "lightgreen", main = "Revenus (milliers)", xlab = "Segment")
  boxplot(Montant ~ Segment, clients, col = "orange", main = "Montant du panier", xlab = "Segment")
}, largeur = 1500, hauteur = 550)
