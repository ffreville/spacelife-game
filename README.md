# Spacelife

Jeu de gestion de colonie en 2D : survivre au crash, bâtir, puis repartir. Godot 4.7, GDScript.

**Jouer en ligne :** https://ffreville.github.io/spacelife-game/

## But du jeu

Trois fins possibles. La plus longue : fouiller une ruine sur chacune des trois planètes, réunir
les fragments d'une ancienne balise et la rebâtir. Les plus courtes : réparer les trois parties du vaisseau et décoller, ou le démonter
entièrement et fonder une colonie (une maison pour tous et assez de nourriture en réserve).

Après un décollage, on peut s'arrêter là ou continuer sur une autre planète avec son équipage
et une soute de 60 unités. Chaque planète (`data/planets/`) a ses règles : sur Givre, le froid
blesse même le jour, sauf près d'un brasero ; sur Ocre, c'est le soleil de midi, sauf sous une toile.

Des tempêtes, annoncées 8 h à l'avance, blessent les colons restés dehors, usent les
bâtiments (réparés ensuite contre du bois) et empêchent de décoller.

Le moral dépend des repas, des nuits, des deuils et des relations. Il change la vitesse de
travail, et un colon à bout s'arrête quelques heures. Ceux qui se croisent deviennent amis ou
rivaux ; une table commune aide.

Un champ nourrit régulièrement, un atelier accélère tout le travail, un paratonnerre protège
ce qui l'entoure.

Au labo, deux personnes étudient des technologies (`data/techs/`) : guérir plus vite, moins
souffrir dehors, cultiver sous serre, agrandir la soute... Elles restent acquises sur les
planètes suivantes.

De temps en temps, un événement (`data/events/`) met le jeu en pause et demande une décision.
Sans réponse sous 10 h, le dernier choix s'applique.

Chaque colon a un métier, un trait (`data/traits/`) et des priorités de travail. Des capsules
de survie tombent parfois : on peut secourir la personne à bord avant que l'air ne manque.

## Lancer

    godot --path .

## Tester

    godot --headless --path . --import
    godot --headless --path . --script res://tests/test_runner.gd
    godot --headless --path . --script res://tests/test_runner.gd -- test_research  # un seul test

## Déployer

Chaque push sur `main` lance les tests, puis publie la version web sur GitHub Pages
(`.github/workflows/pages.yml`).

## Commandes

| Action | Touche |
|---|---|
| Récolter (glisser une zone) | R |
| Construire | B |
| Améliorer un abri en maison | U |
| Annuler (glisser une zone) | X |
| Panneau de l'épave | V, ou clic sur l'épave |
| Tout le monde à l'abri | A |
| Panneau de l'équipe (priorités) | E |
| Recherche | T, ou clic sur le labo |
| Événement en attente | N |
| Fouilles et balise | F, ou clic sur la ruine |
| Capsule de survie | C, ou clic sur la capsule |
| Observer | Échap ou clic droit |
| Menu, volumes | Échap une seconde fois |
| Pause / vitesses | Espace / 1, 2, 3 |

## Organisation

- `sim/` : la simulation, sans affichage (`Colony.tick()`)
- `view/` : dessin de la carte et interface
- `data/` : bâtiments, planètes, technologies et événements en fichiers `.tres`
- `assets/sounds/` : sons générés par `python3 tools/make_sounds.py`

## Sauvegarde

Une seule partie, enregistrée toutes les 20 s, à l'ouverture du menu et quand la fenêtre perd
le focus. Un champ ajouté à `Colony.to_state()` doit avoir une valeur par défaut
à la lecture, pour que les anciennes sauvegardes restent lisibles. En cas de changement
incompatible, incrémenter `HEADER` dans `sim/save_game.gd` : elles seront alors ignorées.
