<p align="center"><img src="docs/icone.png" width="128" alt="Icône de CmdSlide"></p>

<h1 align="center">CmdSlide</h1>

<p align="center">Régler le volume et la luminosité en glissant un doigt sur les bords du trackpad.</p>

<!-- Quand tu as ton GIF : mets-le dans docs/demo.gif, puis retire ces deux lignes de commentaire.
<p align="center"><img src="docs/demo.gif" width="640" alt="Démonstration de CmdSlide"></p>
-->

CmdSlide est une petite app pour la barre des menus de macOS. Tant que **⌘ droite** est maintenue, les bords du trackpad deviennent des curseurs. Dès que la touche est relâchée, le trackpad redevient normal, donc rien ne se déclenche par accident.

| Geste | Effet |
|---|---|
| ⌘ droite + glisser sur le bord droit | Volume |
| ⌘ droite + glisser sur le bord gauche | Luminosité de l'écran intégré |

Le menu permet d'inverser les côtés, de choisir la sensibilité et d'ouvrir l'app au démarrage.

## Installation

Il faut macOS 13 ou plus récent et les outils d'Apple (`xcode-select --install`).

```bash
git clone https://github.com/Nain-portequoi/CmdSlide.git
cd CmdSlide
bash build.sh
```

Le script compile l'app, l'installe dans Applications et la lance. Il faut ensuite l'autoriser dans **System Settings > Privacy & Security > Accessibility**. Cette autorisation est à refaire après chaque recompilation.

## Comment ça marche

| Fichier | Rôle |
|---|---|
| `Trackpad.swift` | Lit la position des doigts avec MultitouchSupport |
| `SliderEngine.swift` | Décide quand un glissement commence, bouge et se termine |
| `KeyAndCursor.swift` | Détecte ⌘ droite et garde le pointeur en place |
| `Levels.swift` | Règle le volume (CoreAudio) et la luminosité (DisplayServices) |
| `HUD.swift` | Affiche le niveau à l'écran, en SwiftUI |

Quelques choix :

- **Un doigt venu du centre ne déclenche rien.** L'app retient où chaque doigt s'est posé, et seul un doigt posé sur le bord compte.
- **La logique est séparée du système.** `SliderEngine` ne fait aucun appel à macOS, ce qui permet de la tester seule.
- **Le pointeur ne peut pas rester bloqué.** Il est replacé à chaque mouvement au lieu d'être détaché du trackpad, et une sécurité le libère si le trackpad ne répond plus.

## Vie privée

L'app ne se connecte pas à internet. Elle écoute seulement les touches de modification (⌘, ⌥, ⇧…), les mouvements du pointeur et le défilement, jamais les lettres tapées.

## Limites

- MultitouchSupport et DisplayServices sont des frameworks privés d'Apple : une mise à jour de macOS peut casser l'app.
- La luminosité des écrans externes n'est pas prévue.

## À propos

Projet personnel de Tom, étudiant en Master 1 d'ingénieur industriel à HELMo Gramme. L'idée, les choix et les essais sur Mac sont de moi. Le code a été écrit avec l'aide de Claude, l'IA d'Anthropic.
