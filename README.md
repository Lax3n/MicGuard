# MicGuard

> Une app macOS qui surveille le micro d'entrée par défaut du système et bascule automatiquement dès qu'un micro blacklisté (AirPods, casque Bluetooth, headset USB bas de gamme) prend la main.

MicGuard vit dans la barre de menu. Quand tu connectes des AirPods, macOS les promeut en entrée audio par défaut — même si tu voulais juste les utiliser en sortie. MicGuard détecte ce changement en temps réel via CoreAudio et rebascule immédiatement vers ton micro de confiance.

## Fonctionnalités

- **Détection temps réel** via `AudioObjectAddPropertyListenerBlock` sur `kAudioHardwarePropertyDefaultInputDevice` — aucun polling.
- **Blacklist par UID** persistée dans `UserDefaults`, stable entre reconnexions d'un même périphérique.
- **Priorité de fallback** configurable implicitement :
  1. Dernier micro "préféré" sélectionné manuellement (s'il est branché)
  2. Micro externe filaire non-blacklisté (USB, Thunderbolt, FireWire, AVB)
  3. Micro intégré du Mac
  4. N'importe quel autre micro autorisé restant
- **Menu barre de menu** :
  - Sections "Autorisés" et "Blacklistés"
  - Clic → sélection + mémorisation comme préféré
  - Option-clic → bascule blacklist/whitelist
- **Fenêtre Préférences SwiftUI** : historique complet de tous les micros jamais détectés, toggle par appareil, protection globale, lancement au démarrage via `SMAppService`.
- **Assistant au premier lancement** qui propose de blacklister les micros Bluetooth/AirPods détectés (transport type + heuristique de nom).
- **Notifications système discrètes** via `UserNotifications` à chaque switch automatique.
- **Override manuel respecté** : si l'utilisateur choisit délibérément un micro blacklisté depuis le menu, la protection est suspendue pour ce micro jusqu'à ce que le default système change de lui-même.
- **Bilingue** : interface française et anglaise, langue sélectionnée automatiquement d'après les *Préférences Système → Langue & Région*.

## Prérequis

- macOS 14 (Sonoma) ou plus récent
- Swift 5.9+ (Xcode 15+ ou Command Line Tools)

## Installation

```bash
git clone https://github.com/<user>/micguard.git
cd micguard
./build_app.sh release
cp -R build/MicGuard.app /Applications/
open /Applications/MicGuard.app
```

L'installation dans `/Applications` est **requise** pour que le toggle "Lancer au démarrage" fonctionne — `SMAppService` refuse d'enregistrer une app lancée depuis un chemin utilisateur.

Ou via le Makefile :

```bash
make install
```

## Usage

| Geste | Effet |
|---|---|
| Clic sur l'icône barre de menu | Ouvre le menu déroulant |
| Clic sur un micro | Le sélectionne et le mémorise comme préféré (si non blacklisté) |
| Option-clic sur un micro | Bascule son statut blacklist ↔ autorisé |
| Menu → *Préférences…* (⌘,) | Ouvre la fenêtre de préférences |
| Menu → *Protection automatique* | Active/désactive le switch global |

## Architecture

```
Sources/MicGuard/
├── MicGuardApp.swift              @main + AppDelegate + UNUserNotifications
├── AudioDevice.swift              Modèle + heuristique de blacklist
├── AudioSystem.swift              Wrappers CoreAudio (get/set default, UID, nom, transport)
├── AudioDeviceManager.swift       @Observable — listeners + logique de switch
├── PreferencesStore.swift         @Observable + UserDefaults + SMAppService
├── MenuBarController.swift        NSStatusItem + NSMenu (AppKit)
├── PreferencesView.swift          SwiftUI @Bindable
└── Resources/
    ├── en.lproj/Localizable.strings
    └── fr.lproj/Localizable.strings
```

Points notables d'implémentation :

- **Identité stable** : `kAudioDevicePropertyDeviceUID` (l'`AudioObjectID` numérique change à chaque session système, l'UID non).
- **Filtrage des périphériques d'entrée** via `kAudioDevicePropertyStreams` scopé `kAudioDevicePropertyScopeInput` (taille > 0).
- **Détection Bluetooth** : `kAudioDeviceTransportTypeBluetooth` + `kAudioDeviceTransportTypeBluetoothLE` + heuristique sur le nom (`AirPods`, `Beats`, `Headset`, etc.).
- **Anti-boucle** : un flag `isProgrammaticSwitch` ignore les événements du listener déclenchés par notre propre écriture du default device.
- **App non-sandboxée** (`com.apple.security.app-sandbox = false`) — requis pour écrire `kAudioHardwarePropertyDefaultInputDevice`. Aucune autre entitlement sensible n'est demandée, et l'app ne capture **jamais** d'audio (pas besoin de la permission micro).
- **Localisation** via `String(localized:, bundle: .module)` et `Text(_, bundle: .module)` ; les `Localizable.strings` sont déclarées comme ressources SPM (`resources: [.process("Resources")]`). Pour ajouter une langue : créer `Sources/MicGuard/Resources/<code>.lproj/Localizable.strings` en partant du fichier anglais comme source.

## Développement

```bash
make dev
# équivalent à : swift run MicGuard
```

Lance l'app en mode accessoire depuis SPM. Limite : `SMAppService` renverra une erreur en l'absence de bundle `.app` — tout le reste (switch auto, menu, préférences, notifications) fonctionne.

Pour régénérer le bundle signé :

```bash
make build        # produit build/MicGuard.app
make clean        # supprime .build et build/
```

## Dépannage

- **Icône absente dans la barre de menu** : barre saturée. Cacher un item (p.ex. l'horloge via Contrôle des Réglages).
- **Switch ne se déclenche pas** : vérifier que *Protection automatique* est coché et que le micro figure bien dans la section *Blacklistés*.
- **"Lancer au démarrage" échoue** : l'app doit être dans `/Applications`. Regarder `log stream --predicate 'subsystem == "com.apple.xpc.smd"'` pour le détail.
- **CoreAudio refuse d'écrire le default input** : s'assurer que `Resources/MicGuard.entitlements` a bien `com.apple.security.app-sandbox = false` (c'est le cas par défaut). Re-signer avec `./build_app.sh release`.

## Licence

MIT — voir [LICENSE](LICENSE).
