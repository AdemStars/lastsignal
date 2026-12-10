# Modèles 3D de Last Signal

Tous les modèles sont fabriqués par du code (aucun fichier Blender à la main) :

- `lsmodel.py` : formes simples (plaques aux coins arrondis, cylindres, dômes, parabole, câbles).
- `items_phones.py`, `items_gadgets.py`, `items_computers.py` : un modèle + une texture par objet.
- `build_models.py` : écrit `media/models_X/LastSignal/<Nom>.glb` et `media/textures/LastSignal/<Nom>.png`.
- `gen_scripts.py` : écrit `media/scripts/LastSignal_models.txt` et ajoute `StaticModel` /
  `WorldStaticModel` aux objets de `LastSignal_items.txt`. Les réglages de la main sont dans `HAND`.

```
python3 -m venv /tmp/bpyenv && /tmp/bpyenv/bin/pip install bpy pillow
/tmp/bpyenv/bin/python tools/models/build_models.py [--preview /tmp/apercu] [Nom ...]
python3 tools/models/gen_scripts.py
```

Unités : mètres, taille réelle (`scale = 1.0` dans le script). Objet posé sur z = 0 ;
téléphones couchés, écran vers le haut, haut du téléphone vers +Y (Blender).
Dessins originaux uniquement : aucun logo ni design officiel.
