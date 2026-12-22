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
| Pause / vitesses | Espace / 1, 2, 3 |

## Organisation

- `sim/` : la simulation, sans affichage (`Colony.tick()`)
- `view/` : dessin de la carte et interface
- `data/` : bâtiments et planètes en fichiers `.tres`
