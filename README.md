# Spacelife

Jeu de gestion de colonie en 2D : survivre au crash, bâtir, puis repartir. Godot 4.7, GDScript.

**Jouer en ligne :** https://ffreville.github.io/spacelife-game/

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
| Construire un abri | B |
| Améliorer un abri en maison | U |
| Annuler (glisser une zone) | X |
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
le focus. Si le contenu de `Colony.to_state()` change, incrémenter `HEADER` dans
`sim/save_game.gd` : les anciennes sauvegardes seront ignorées.
