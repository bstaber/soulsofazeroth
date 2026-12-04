# Souls of Azeroth

Une touche Dark Souls / Elden Ring dans WoW: Forever (interface 16001).

## Installation

1. Fermer le jeu.
2. Copier le dossier `SoulsOfAzeroth` dans
   `World of Warcraft\_forever_\Interface\AddOns\`
   (le fichier `SoulsOfAzeroth.toc` doit être directement dans `AddOns\SoulsOfAzeroth\`).
3. Lancer le jeu et vérifier que l'addon est coché dans la liste des addons.

## Ce que fait l'addon

| Moment | Ce qui s'affiche |
|---|---|
| Mort | VOUS ÊTES MORT (rouge, fondu lent) |
| Retour à la vie | ÂMES / RUNES RÉCUPÉRÉES |
| Boss de donjon ou de raid tué | VICTOIRE ACQUISE / GRAND ENNEMI ABATTU + nom du boss |
| Élite, rare ou boss mondial tué en extérieur | ENNEMI ABATTU / GRAND ENNEMI ABATTU |
| Repos (auberge, ville, feu de camp) | FEU ALLUMÉ / SITE DE GRÂCE DÉCOUVERT |
| Niveau supérieur | NIVEAU X |
| Changement de zone | Nom de la zone, avec « Nouvelle région découverte » la première fois |
| Donjon / combat de boss | Musique personnalisée (optionnelle) |
| Première connexion | La dédicace (modifiable en haut de `Core.lua`) |

## Commandes

- `/souls` : activer / désactiver
- `/souls test all` : joue tous les effets à la suite (ou `/souls test death`, `boss`, `rest`…)
- `/souls style ds|er|mix` : textes Dark Souls, Elden Ring, ou mélange au hasard
- `/souls lang fr|en|auto` : « VOUS ÊTES MORT » ou « YOU DIED »
- `/souls music on|off`, `/souls sfx on|off`
- `/souls dedicace` : rejoue la dédicace

## Sons et musiques

Mettre des fichiers `.ogg` dans `sounds\` avec ces noms exacts (tous facultatifs) :

| Fichier | Quand |
|---|---|
| `you_died.ogg` | mort |
| `victory.ogg` | boss tué (style Dark Souls) |
| `felled.ogg` | boss ou élite tué (style Elden Ring) |
| `bonfire.ogg` | repos (style Dark Souls) |
| `grace.ogg` | repos (style Elden Ring) et dédicace |
| `retrieved.ogg` | retour à la vie |
| `levelup.ogg` | niveau supérieur |
| `new_area.ogg` | nouvelle zone découverte |
| `activate.ogg` | activation avec `/souls` |
| `music\dungeon.ogg` | musique en donjon |
| `music\boss.ogg` | musique pendant un combat de boss |

- Si un bruitage manque, l'addon utilise un son de WoW à la place.
- La musique est désactivée par défaut : une fois les deux fichiers en place, taper `/souls music on`. La musique du jeu doit être activée dans les options de son.
- **WoW ne détecte les nouveaux fichiers qu'au lancement** : après en avoir ajouté, il faut quitter et relancer le jeu (un `/reload` ne suffit pas).
- Conversion en `.ogg` : `ffmpeg -i son.wav -c:a libvorbis -q:a 5 son.ogg`

## Police (facultatif)

Par défaut, l'addon utilise Morpheus, la police gothique fournie avec WoW. Pour une police
plus proche des Souls (par exemple Optimus Princeps), la placer dans `fonts\title.ttf`.
Vérifier que sa licence autorise l'usage voulu avant de la redistribuer.

## En cas de problème

- `/console scriptErrors 1` pour afficher les erreurs Lua, ou installer BugSack.
- `/souls debug` affiche les erreurs internes de l'addon dans le chat.

## Publication sur CurseForge

L'addon est accepté tel quel (code lisible, gratuit). Pour une version publique, ne pas
inclure de sons ou de musiques tirés de Dark Souls ou d'Elden Ring : ne livrer que le code,
et laisser les sons intégrés de WoW ou des sons libres de droits.
