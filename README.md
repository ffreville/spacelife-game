# Spacelife

Jeu de gestion de colonie en 2D : survivre au crash, bâtir, puis repartir. Godot 4.7, GDScript.

**Jouer en ligne :** https://ffreville.github.io/spacelife-game/

## But du jeu

Deux fins possibles : réparer les trois parties du vaisseau et décoller, ou le démonter
entièrement et fonder une colonie (une maison pour tous et assez de nourriture en réserve).

Après un décollage, on peut s'arrêter là ou continuer sur une autre planète avec son équipage
et une soute de 60 unités. Chaque planète (`data/planets/`) a ses règles : sur Givre, le froid
blesse même le jour, sauf près d'un brasero.

Des tempêtes, annoncées 8 h à l'avance, blessent les colons restés dehors, usent les
bâtiments (réparés ensuite contre du bois) et empêchent de décoller.

Un champ nourrit régulièrement, un atelier accélère tout le travail, un paratonnerre protège
ce qui l'entoure.

Chaque colon a un métier, un trait (`data/traits/`) et des priorités de travail. Des capsules
de survie tombent parfois : on peut secourir la personne à bord avant que l'air ne manque.

## Lancer

    godot --path .

## Tester

    godot --headless --path . --import
    godot --headless --path . --script res://tests/test_runner.gd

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
| Capsule de survie | C, ou clic sur la capsule |
| Observer | Échap ou clic droit |
| Menu, volumes | Échap une seconde fois |
| Pause / vitesses | Espace / 1, 2, 3 |

## Organisation

- `sim/` : la simulation, sans affichage (`Colony.tick()`)
- `view/` : dessin de la carte et interface
- `data/` : bâtiments et planètes en fichiers `.tres`
- `assets/sounds/` : sons générés par `python3 tools/make_sounds.py`

## Sauvegarde

Une seule partie, enregistrée toutes les 20 s, à l'ouverture du menu et quand la fenêtre perd
le focus. Un champ ajouté à `Colony.to_state()` doit avoir une valeur par défaut
à la lecture, pour que les anciennes sauvegardes restent lisibles. En cas de changement
incompatible, incrémenter `HEADER` dans `sim/save_game.gd` : elles seront alors ignorées.
