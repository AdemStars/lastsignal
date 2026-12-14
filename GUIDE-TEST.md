# Guide de test de Last Signal (lots 1 à 9)

## Avant de commencer

1. Ferme complètement Project Zomboid, puis relance-le (les nouveaux fichiers ne sont lus qu'au démarrage).
2. Lance le jeu en **mode debug** (Steam : clic droit sur Project Zomboid > Propriétés > Options de lancement : `-debug`).
   Les menus `[Test]` n'apparaissent qu'en mode debug.
3. Nouvelle partie : dans les **options de partie (sandbox)**, une page **Last Signal** permet de régler
   la coupure du réseau, l'époque stricte 1993 et la quantité de butin.
4. Au début de la partie, ton personnage reçoit le **kit de test** : les 3 téléphones, les chargeurs,
   des écouteurs, 3 livres audio, un relais portatif, un Flipper Zero, un brouilleur, un capteur,
   une prise connectée, un traceur GPS et un tournevis.
   Avec le lot 8, le kit est redonné (version 4) avec en plus : bipeur, détecteur de signal, batterie externe,
   panneau solaire, dynamo de vélo, coque étanche, pièces de démontage, capteur d'ouverture, caméra, pont radio,
   serveur de données, brouilleur fixe, kit d'antenne, parabole, répondeur, carte de visite, post-it,
   2 prises connectées et un talkie-walkie.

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
| Nokia | Touches 2/8 pour naviguer, 5 pour valider, * pour la lampe | Menu, SMS, Signal, Serpent, Réglages ; lot 8 : Appeler, Livres audio, Minuteur, SOS |
| 8 | Clic droit sur le Flipper Zero > Allumer | Réseaux privés (écouter, s'infiltrer, couper), portes de garage, voiture, détecteur de traceur/brouilleur, SOS vrais/faux, faux SOS |
| 8 | Clic droit sur le bipeur, le détecteur de signal | Derniers messages ; force du signal, relais le plus proche, « OK : balayer les environs » |
| 8 | App Outils (iPhone) / tiroir (Pixel) | Téléphone (appels, numéros cachés), Dictaphone, Localiser, Groupe (tableau), Caméras, Couverture |
| 8 | App Jeux (téléphones) et Jeux (ordinateur) | Serpent, Blocs, Casse-briques, Réussite |
| 8 | Clic droit sur un téléphone (en combat, sous la pluie) | Écran fissuré puis cassé, téléphone mouillé (6 h), coque étanche, changer l'écran et la batterie, batterie externe, soleil, dynamo |
| 8 | Clic droit sur une pièce (carte électronique, antenne…) | Fabriquer (Last Signal) : 13 objets selon le niveau d'Électricité |
| 8 | Clic droit sur le kit d'antenne, la parabole, la caméra, le pont radio, le serveur, le brouilleur fixe | Installation ; ensuite clic droit au sol : état, vérifier le courant, démonter et reprendre |
| 8 | Clic droit sur un générateur, une porte de garage, une porte (avec prise connectée / capteur d'ouverture) ; maison avec alarme | Pilotage depuis l'app Maison, SMS quand une porte s'ouvre ou quand l'alarme sonne |
| 8 | Clic droit sur un talkie-walkie | « Parler au réseau téléphonique » (il faut un pont radio en marche à moins de 1,5 km) |
| 8 | Carte de visite, post-it, répondeur ; téléphone trouvé dans le monde | Numéros cachés à appeler, messages du répondeur, anciens SMS du propriétaire (Ray, Pigtail Road…) |
| 8 | Ordinateur : navigateur, console | Gazette de Knox County, Le coin de Bob, pare-feu de tes réseaux, forum bloqué sans serveur de données après la coupure |
| 8 | Mode debug : clic droit au sol > `[Test] Last Signal : sites` | Créer la station de Pigtail Road, le central d'Otter Creek, une station de radio ; apprendre le dessin d'une cabine |
| 9 | Écrire un SMS, un nom de contact, un code | Le clavier s'affiche DANS le téléphone : AZERTY sur iPhone et Pixel (touche 123 pour les chiffres et é è à ç), touches multi-appui sur le Nokia (2 = a b c 2 à ç), boîte Bastion OS sur l'ordinateur. Entrée ou OK pour envoyer, Échap pour annuler |
| 9 | Messages, Contacts (iPhone, Pixel) ; Réglages (Nokia) | Chaque téléphone a son numéro (555-xxxx). « Mon numéro » le donne aux joueurs à moins de 6 m ; « + » ajoute un contact ; un SMS envoyé à un téléphone éteint ou rangé arrive quand il est rallumé avec du réseau |
| 9 | Inventaire : téléphones, batterie externe, brouilleur | Barre « Batterie (état) » colorée avec le pourcentage, comme une pile |
| 9 | iPhone : icône Messages avec un SMS non lu | Pastille rouge ronde |
| 9 | Nouvelle partie (ou partie existante) | Tous les locaux techniques, salles de contrôle et stations de radio de la carte deviennent des relais (en panne au départ). En mode debug, la liste des pièces trouvées est écrite dans `Zomboid\Lua\LastSignal_pieces.txt` |
| 9 | Clic droit sur un camion de télévision (van avec parabole) | « Déployer l'antenne (relais mobile) » : réseau à 1,2 km tant que le moteur tourne ou que la batterie tient. Le relais s'arrête si le camion bouge |
| 9 | Clic droit sur le serveur de données, le kit d'antenne, la parabole, le pont radio, le brouilleur fixe ou le relais privé > « Poser : … (choisir l'endroit) » | Un fantôme de l'objet suit la souris (rouge = impossible ici ; R pour tourner ; antenne et parabole seulement dehors). Clic gauche : le personnage va l'installer, l'objet apparaît pour de vrai. Clic droit dessus > « Ramasser » pour le reprendre. Les dessins viennent des meubles du jeu : la liste trouvée est dans `Zomboid\Lua\LastSignal_tuiles.txt` |
| 9 | Clic droit près d'un relais > « Panneau du relais » | Baie télécom avec voyants (courant, signal, alarme, accès privé), interrupteur Marche/Arrêt et 5 touches : État, Réglages (puissance faible / normale / forte, renommer), Accès (mot de passe, membres, admin, pare-feu), Journal, Entretien (réparer, vérifier le courant, démonter). Celui qui répare un relais en devient responsable |
| 9 | App Mes antennes (iPhone, Pixel) ; console de l'ordinateur | Toucher un relais que tu gères ouvre son panneau à distance (il faut du réseau) |
| 9 | Bas gauche de l'écran ; flèche du haut (touche à changer dans Options > Mods > Last Signal) | Rangé, le téléphone laisse dépasser son haut (heure, réseau, batterie). Un clic dessus ou la flèche du haut le sort ; la même touche ou le bouton de verrouillage le range. « Éteindre » le fait disparaître jusqu'à ce qu'on le rallume. Un appel entrant le fait sortir tout seul |
| 9 | App Route (iPhone, Pixel) | La vraie carte du jeu, entièrement découverte, avec les noms des rues. Point bleu = toi. Glisser pour bouger, molette ou + / - pour zoomer, cible pour se recentrer. « Où aller ? » : tes points, les traceurs, les signalements, triés par distance (Rechercher filtre par nom). Un appui sur la carte pose une épingle : « Itinéraire » lance le guidage (bandeau vert « Tournez à droite », ligne bleue, temps restant et heure d'arrivée ; à vol d'oiseau). Bouton orange : signaler une horde, un danger, du ravitaillement, un refuge (réseau requis) ; sur un signalement, « Là » le garde 48 h de plus, « Parti » le retire (auteur ou 2 joueurs) |
| 9 | App Instants (iPhone, Pixel) > « + » | Vraie photo : l'interface disparaît une demi-seconde, le jeu prend une capture, puis l'aperçu s'affiche (« Développement... » pendant 1 à 2 s). Écrire une légende, « Publier ». La photo apparaît dans le fil et le fichier est dans `Zomboid\Screenshots` (lastsignal_....png). En multijoueur, les autres voient la fiche du lieu à la place de l'image |
| 10 | App Téléphone (iPhone, Pixel) ; menu « Journal » (Nokia) | Onglets « Récents » et « Contacts ». Chaque appel s'inscrit : sortant, entrant (avec la durée), manqué (en rouge), refusé, sans réponse. Toucher une ligne rappelle. Pastille rouge sur l'icône Téléphone et « 1 appel(s) manqué(s) » sur l'accueil du Nokia. En debug : clic droit sur le téléphone > `[Test] Appel manqué` |
| 10 | Fouiller des zombies, des boîtes à gants | Téléphones, bipeurs, écouteurs, cartes de visite, post-it, montres connectées ; chargeurs et boîtiers connectés dans les boîtes à gants |
| 10 | Clic droit sur un camion de télévision | L'option n'apparaît qu'à 4 m ou moins du camion |
| 10 | Menus `[Test]` | Chaque action affiche un message (réseau coupé avec le nombre de barres, SMS reçu, relais créé ou déjà présent). « Créer ici le siège / un grand relais » change la sorte du relais s'il y en a déjà un sur place |
| 10 | Lampe (iPhone, Pixel, Nokia) | Faisceau plus fort et plus large, et une lumière blanc bleuté devant le personnage |
| 10 | App Météo | Fond de ciel (bleu le jour, nuit, gris s'il pleut), grosse température avec le signe moins et le degré, « Nuit claire » la nuit, Ressenti / Vent / Humidité / Précipitations, prévisions sur 5 jours avec min et max. Sans réseau : dernières mesures gardées |
| 10 | Boîtier connecté + tournevis, clic droit sur une voiture (4 m) | « Installer le boîtier connecté » (Électricité 1). App Clés : « + » copie la clé que tu as sur toi ; Ouvrir / Fermer jusqu'à 30 m ; Démarrer au volant sans la vraie clé (plus de câbles) ; Trouver lance l'itinéraire vers la voiture. Sans boîtier : « Pas de boîtier connecté ». La touche de démarrage du jeu marche aussi avec la clé du téléphone |
| 10 | Montre connectée portée au poignet (clic droit > porter) | App Santé complète : coeur, température, faim, soif, fatigue, stress, blessures. Sans montre : seulement le podomètre (pas du jour, distance) |
| 10 | Poser un appareil (serveur, antenne, parabole, pont radio, brouilleur, relais privé, caméra) | Le fantôme suit la souris. Dessins : baie de serveurs, parabole, radio militaire, radio ham, caméra CCTV. Un message dit si la pose échoue |
| 10 | App Route : « Itinéraire » | La ligne bleue suit les rues ; le bandeau dit « Tournez à droite · dans 120 m · nom de la rue ». Le temps restant compte la distance par la route. Hors du trajet de plus de 30 m : nouveau calcul. Au premier guidage, « Calcul de l'itinéraire... » pendant quelques secondes |
| 10 | Ranger le téléphone (flèche du haut ou bouton de verrouillage) | Le téléphone descend sous le bord de l'écran : on ne voit plus que son haut (heure, réseau). Avant, le jeu le gardait entier à l'écran. Sorti, on peut le déplacer à la souris sans qu'il sorte de l'écran |
| 11 | Sortir un téléphone (clic droit > ouvrir, ou flèche du haut) | Le personnage prend le téléphone dans une main libre (main gauche d'abord, l'arme reste dans la main droite) et on voit le téléphone en 3D dans sa main. Le ranger ou le fermer le remet dans l'inventaire (sauf si la lampe est allumée). Option de la partie : « Téléphone en main quand on l'utilise » |
| 11 | Poser un objet du mod par terre (glisser hors de l'inventaire) | Chaque objet a son modèle 3D : téléphones, chargeurs, cassettes, gadgets, antennes, parabole, serveur... |
| 11 | Clic droit sur un objet du mod > `[Test] Régler le modèle 3D` | Fenêtre de réglage : décalage, rotation et taille, dans la main ou au sol. Le modèle bouge tout de suite. Le bouton « Écrire dans console.txt » note le réglage pour Claude |
| 11 | Baie de serveurs (kit de test v6) posée par terre | Grande armoire noire en 3D avec des serveurs rangés. On l'ouvre comme un sac posé au sol : elle n'accepte que les serveurs de données (50 de capacité) |
| 11 | Option de la partie « Version française des objets » (Automatique / Toujours / Jamais) | Sur une carte Project France (ou avec « Toujours ») : chargeur et prise connectée à prise ronde, répondeur en français avec cordon et prise en T, bipeur bleu « RAPPELER », carte de visite tricolore, avec leurs icônes. Un message « objets en version française » apparaît dans console.txt |
| SIM | Kit de test v7 : deux cartes SIM | « Carte SIM Knox Cellular (555-xxxx) » avec le code PIN 1234, et « Carte SIM Riverside Mobile » sans code |
| SIM | Ton ancien téléphone (partie déjà commencée) | Il garde son numéro sur une SIM AmeriGlobe sans code. Ses contacts et ses messages restent dans le téléphone |
| SIM | Clic droit sur un téléphone > « Retirer la carte SIM » | La carte arrive dans l'inventaire. Téléphone sans SIM : « Pas de carte SIM » (accueil Nokia, Paramètres > Carte SIM, Contacts), SMS et appels refusés, sauf le 911. Les contacts sont toujours là |
| SIM | Clic droit sur le téléphone > « Mettre une carte SIM » (ou clic droit sur la carte > « Mettre dans ») | L'écran se ferme ; à la prochaine ouverture, le téléphone demande le code PIN sur le pavé. 3 erreurs : SIM bloquée. Paramètres > Carte SIM (Nokia : Réglages > SIM) redemande le code |
| SIM | SIM bloquée + Flipper Zero (Électricité 3) | Clic droit > « Débloquer la SIM (Flipper Zero) » : plus de code PIN |
| SIM | Après la grande panne : réseau par opérateur | Chaque relais de la carte appartient à un opérateur (panneau du relais > État > Opérateur ; app Mes antennes). Une SIM d'un autre opérateur n'y capte pas, sauf si on ouvre l'itinérance (panneau > Réglages > Itinérance : Ouvrir). En itinérance, le réseau s'appelle « Knox Cellular (itin.) ». Les antennes, paraboles et camions des joueurs servent toutes les SIM |
| SIM | Téléphones trouvés dans le monde | 1 fois sur 10 sans SIM ; sinon une fois sur deux avec un code PIN (souvent 0000 ou 1234, parfois donné par un SMS de « Maman »). Cartes SIM dans les magasins d'électronique, les bureaux et sur les zombies |
| 11 | Kit de test v9 | 4 portables (Portable 486, PowerBook, Portable 2026, MacBook) à 100 % de batterie, sans mot de passe, et un Macintosh à poser |
| 11 | Clic droit sur un portable > « Allumer le MacBook (batterie 100 %) » | Démarrage (2 à 4 s, un clic accélère), puis le bureau du système : MacBook = macOS, PowerBook = Système 7, Portable 486 = Windows 3.1 ou Linux 0.99, Portable 2026 = Windows ou Linux. La batterie se voit en haut ou en bas à droite et baisse en jouant (3 h pour 1993, 12 à 15 h pour 2026). À 0 % : il s'éteint. « Recharger sur une prise » dans une pièce avec du courant |
| 11 | Poser le Macintosh (clic droit > Placer, sur une table) puis clic droit dessus | « Utiliser le Macintosh » : le personnage s'approche et l'allume. Sans courant : grisé. Après le premier allumage, le menu dit aussi le système, par exemple « (Système 7) » |
| 11 | Clic droit sur un ordinateur du jeu (bureaux, maisons) | « Utiliser l'ordinateur ». Au premier allumage, son système est tiré au hasard : Windows 3.1 (55 %), Système 7 (25 %), Linux 0.99 (10 %), un système de 2026 (10 %, jamais avec l'Époque stricte 1993). Près d'un relais : Bastion OS |
| 11 | Mode debug : clic droit sur un ordinateur > « [Test] Système de l'ordinateur » | Choisir un des 7 systèmes pour les voir tous ; aussi « Verrouiller (mot de passe : test) » et « Mettre un virus » |
| 11 | Ordinateur verrouillé (environ 1 PC du jeu sur 3) | Écran de session : « Mot de passe » (saisie dans l'écran), « Indice » (s'écrit sous les boutons), « Pirater » (Électricité 4, ou 2 avec un Flipper Zero), « Éteindre ». Le mot de passe est aussi sur un post-it rangé dans un meuble proche : clic droit sur le post-it > Lire. Une fois entré, le PC se souvient de toi |
| 11 | Les apps (toutes les versions) | Antennes, Messagerie (tes SMS du téléphone), Serveur de fichiers (avec réseau), Surveillance (caméras et capteurs), Scanner radio, Web 93 (ou Minitel en France), Archives (à déchiffrer, Électricité 2), Courrier de l'ancien propriétaire (lire un courrier apprend des numéros), Encyclopédie (un peu d'XP, une fois par article), Tableur (inventaire des meubles à 12 cases), Agenda et journal, Graveur (notes vers le téléphone et retour), Antivirus, Bloc-notes, Jeux, Démineur, Thèmes (3 fonds par système), Éteindre |
| 11 | App Jeux de l'ordinateur | Serpent (boutons flèches), Blocs, Casse-briques, Réussite, Flipper (« Lancer », puis « Batteur G » / « Batteur D »). Le Flipper est aussi dans l'app Jeux des smartphones |
| 11 | Virus (1 PC du jeu sur 10) | Lettres vertes qui tombent, ou fenêtre « GAGNANT » qui revient ; parfois « Erreur générale » à l'ouverture d'une app. Antivirus > « Nettoyer le disque » (sûr avec Électricité 2) |
| 11 | Project France (mod Project France actif, ou option de partie « France » une fois la branche des modèles 3D fusionnée) | Minitel « 3615 SURVIE » à la place du Web 93 : messagerie, météo des Yvelines en °C, annuaire, consignes de la Préfecture, troc, relais France Télécom. Noms français dans le courrier et l'agenda, scanner sur des fréquences françaises. Téléphones : 112, 15, 17 et 18 répondent même sans réseau, le 14 = France Télécom, plus de 911. Météo du téléphone en °C |
| A (compagnon) | Options de la partie (bac à sable) > Last Signal > « App compagnon (téléphone réel) » : cocher, puis lancer la partie avec un téléphone sur soi | Après une minute de jeu, le fichier `C:\Users\<toi>\Zomboid\Lua\LastSignal_compagnon_etat.txt` existe. Ouvre-le dans le Bloc-notes : ligne `ETAT` (date et heure du jeu), ligne `J` avec ton nom, le modèle, la batterie en %, les barres, le réseau et ton numéro, puis tes derniers SMS (lignes `M`). Rouvre-le quelques minutes plus tard : la batterie a baissé. Dernière ligne : `FIN` |
| A (compagnon) | Poser un capteur de porte, ouvrir la porte, ou recevoir un SMS | Le fichier `LastSignal_compagnon_alertes.txt` reçoit une ligne `A` numérotée (capteur, sms, camera, relais...) |
| A (compagnon) | Vider la batterie du téléphone (ou l'enlever de l'inventaire), puis déclencher le capteur | Ligne `J` à 0 %, et plus aucune nouvelle alerte : plus de batterie, plus de téléphone. Option décochée : aucun fichier n'est écrit |
| P (position) | iPhone ou Pixel : Messages > une conversation > bouton bleu « + » à gauche de la saisie | Écran Position : « Envoyer ma position », « Envoyer un de mes points » (points de l'app Route), « Choisir sur la carte » (toucher un endroit puis « Envoyer »). Le message montre une petite carte avec une épingle, la distance et la direction |
| P (position) | Toucher la petite carte d'un message | L'app Route s'ouvre sur l'endroit ; « Itinéraire » lance le guidage |
| P (position) | Écran Position > « 1 heure », « Jusqu'à 8 h » ou « Toujours » | Partage en direct : l'autre reçoit « Je partage ma position en direct » et te voit dans Localiser > Personnes et sur la carte de Route (rond vert avec ton initiale, et ton trajet en pointillés). « Arrêter le partage » le coupe |
| P (position) | Localiser > onglet « Personnes » | Les amis qui te partagent leur position : distance, direction, « vu il y a… ». Gris si leur téléphone est éteint ou sans nouvelles depuis 30 min, rouge pour un SOS. Toucher un ami : sa fiche (flèche, « Voir sur la carte », « Itinéraire » qui suit l'ami, « Suivre sur la montre », « Me cacher de lui ») |
| P (position) | Localiser > Personnes > « Ma position » | Qui te voit, « Arrêter » pour chacun, « Mode fantôme (tout cacher) », partage avec ton groupe |
| P (position) | Groupe > Discussion > « Partager ma position » | Tous les membres te voient. Boutons « Carte du groupe » et « SOS » |
| P (position) | Route > bouton orange > « Groupe » (si tu es dans un groupe) | Épingles du groupe : Butin, Horde, Danger, RDV, avec une note. Seul ton groupe les voit ; elles disparaissent après 3 jours, « Retirer » les enlève |
| P (position) | Localiser > Personnes > « SOS » | Balise SOS pendant 2 h : ton groupe et ceux à qui tu partages ta position reçoivent « SOS ! » avec ta position et te voient en rouge |
| P (position) | Localiser > Personnes > « Zones » > « + » (ou un point de Route) | Zone d'alerte de 30 m : message « X est arrivé : Base » ou « a quitté » quand un ami qui te partage sa position entre ou sort |
| P (position) | Nokia : Menu > « 8 Position » | Envoyer ma position, Partager 1 h, Partager jusqu'à 8 h, Arrêter, Amis, Balise SOS. Le Nokia n'a pas de GPS : sa position est à 150 m près (grand halo pâle sur la carte des amis). Dans un message, une position s'écrit en texte (`@ rue, distance direction`) |
| P (position) | Flipper Zero > « Positions » (Électricité 3) | « Écouter le relais » pendant 1 h : tu vois les positions partagées qui passent par le relais le plus proche, même celles qui ne te sont pas destinées |
| P (position) | Flipper Zero > « Fausse position » (Électricité 5) | Tes amis te voient 500 m plus loin (ou sur un de tes points) pendant 3 h, sans trajet. « Arrêter » dans le Flipper ou dans « Ma position » |
| P (position) | Montre connectée au poignet + « Suivre sur la montre » | Petite flèche en bas à droite de l'écran avec la distance et le nom de l'ami (rouge pour un SOS) |
| P (position) | Partage en direct pendant une heure de jeu | La batterie du téléphone qui partage baisse plus vite. Avec un brouilleur à côté, ta position ne part plus |
| P (position) | En solo : allumer un téléphone trouvé (4 fois sur 10) | Un ancien message (« Papa », « Kev », « Grand-mère ») contient la position d'une cache. Aller à moins de 5 m : un sac de sport avec de l'eau, des conserves, des bandages apparaît par terre |

## Ce qui reste incertain (à confirmer en jeu)

- Les noms exacts des armoires des locaux techniques : on les apprend avec le menu `[Test]`.
- Les cabines téléphoniques : même chose, le menu `[Test] Last Signal : sites` apprend leur dessin.
- Les coordonnées du siège AmeriGlobe, de Pigtail Road et du central d'Otter Creek : à noter en jeu (menu `[Test]`).
- Les portes de garage, alarmes de maison et générateurs : les noms de fonctions de la Build 42 sont protégés par `pcall`.
- Les noms des pièces des autres locaux réseau : envoie `LastSignal_pieces.txt` pour en ajouter.
- Les dessins des objets posables : s'ils ne te plaisent pas, envoie `LastSignal_tuiles.txt` pour en choisir d'autres. Sans dessin trouvé (la caméra par exemple), l'ancienne installation invisible reste utilisée.
- Le clavier : si une touche du vrai clavier ne s'écrit plus après un clic, clique à nouveau dans le téléphone.
- La carte de l'app Route utilise le même moteur que la mini-carte du jeu. Si elle ne s'affiche pas, un quadrillage la remplace : envoie `console.txt`. Le trajet par les rues se calcule à partir du plan des rues de la carte : si la ligne reste droite, cherche « Plan des rues » dans `console.txt`.
- Les photos d'Instants : si l'aperçu reste sur « Photo impossible », envoie `console.txt` (la capture du jeu ou la lecture de l'image a échoué).
- Le multijoueur : tout est prévu côté serveur, mais il faut un test à deux joueurs.
- Quelques fonctions du jeu ont changé de nom avec la Build 42 ; le mod essaie les deux versions.
- La lumière froide de la lampe et la montre connectée (dessin 3D de la montre digitale du jeu) : à vérifier en jeu.
- Le démarrage avec le boîtier : la fonction du jeu `tryStartEngine` est utilisée comme la vraie clé.
- Les modèles 3D (lot 11) : la taille réelle et la position dans la main sont des valeurs de départ. Si le téléphone est trop grand, trop petit ou mal tenu, utilise `[Test] Régler le modèle 3D` puis « Écrire dans console.txt ».
- Opérateurs : sur Project France, France Télécom et SFR (vrais noms) ; au Kentucky, AmeriGlobe, Knox Cellular et Riverside Mobile. La carte Project France est reconnue par l'option de partie « France » (automatique : nom de la carte ou d'un mod actif) : à vérifier avec le vrai mod.
- Ordinateurs posés : chaque PC posé par terre montre son modèle 3D. Le menu « Utiliser » cherche les objets posés sur la case cliquée. En multijoueur, les données d'un portable posé (mot de passe connu, batterie) restent dans l'objet : à vérifier à deux.
- Le post-it du mot de passe va dans le meuble le plus proche (8 cases, même étage) au premier allumage : s'il n'y a aucun meuble, pas de post-it.
- Partage de position : tout se passe sur le serveur ; à deux joueurs, vérifier que l'ami apparaît et bouge (une mise à jour par minute de jeu quand on marche). Le sac de la cache (`Base.Bag_DuffelBag`) est créé avec `instanceItem` de la Build 42 : si rien n'apparaît, envoie `console.txt`.
