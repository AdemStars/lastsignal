# Guide de test de Last Signal (lots 1 à 7)

## Avant de commencer

1. Ferme complètement Project Zomboid, puis relance-le (les nouveaux fichiers ne sont lus qu'au démarrage).
2. Lance le jeu en **mode debug** (Steam : clic droit sur Project Zomboid > Propriétés > Options de lancement : `-debug`).
   Les menus `[Test]` n'apparaissent qu'en mode debug.
3. Nouvelle partie : dans les **options de partie (sandbox)**, une page **Last Signal** permet de régler
   la coupure du réseau, l'époque stricte 1993 et la quantité de butin.
4. Au début de la partie, ton personnage reçoit le **kit de test** : les 3 téléphones, les chargeurs,
   des écouteurs, 3 livres audio, un relais portatif, un Flipper Zero, un brouilleur, un capteur,
   une prise connectée, un traceur GPS et un tournevis.

Si quelque chose ne marche pas, envoie le fichier `C:\Users\<toi>\Zomboid\console.txt` (ou dis-le, Claude le lit).

## Ce qu'il faut tester

| Lot | Où | À vérifier |
|-----|----|-----------|
| 1 | Clic droit sur un téléphone > Allumer | Écran d'accueil, Messages (SMS d'AmeriGlobe), Contacts, Horloge (réveil), Lampe, Paramètres |
| 2 | Clic droit sur une armoire de local technique | Menu `[Test] Last Signal` > « Sprite : … (en faire un relais) ». Ensuite : Réparer (tournevis + 2 ferrailles électroniques, Électricité 2) |
| 2 | Clic droit sur un téléphone > `[Test] Couper le réseau` | Barres de réseau à zéro, puis retour grâce à un relais réparé et alimenté |
| 3 | App Livres audio / Musique (iPhone, Pixel) | Écoute, XP une seule fois par livre, bruit sans écouteurs |
| 4 | Apps Météo, Route, Instants, Paramètres | Météo (réseau requis), points enregistrés, signalements, publications |
| 5 | Clic droit sur le relais portatif / le brouilleur ; app Signal | Réseau privé avec mot de passe, brouilleur qui coupe le signal, piratage avec le Flipper |
| 6 | Clic droit sur un ordinateur de bureau (avec électricité) | Bastion OS : navigateur Web 93, forum, bloc-notes, démineur, console réseau |
| 7 | Apps Maison, Clés, Notes, Santé, Troc, Jeux ; capteur, prise, traceur | Alertes du capteur par SMS, lumière pilotée, clé de voiture copiée, serpent, démontage au tournevis |
| Nokia | Touches 2/8 pour naviguer, 5 pour valider, * pour la lampe | Menu, SMS, Signal, Serpent, Réglages |

## Ce qui reste incertain (à confirmer en jeu)

- Les noms exacts des armoires des locaux techniques : on les apprend avec le menu `[Test]`.
- Le multijoueur : tout est prévu côté serveur, mais il faut un test à deux joueurs.
- Quelques fonctions du jeu ont changé de nom avec la Build 42 ; le mod essaie les deux versions.
