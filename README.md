# Appel Sport Collège — Projet (GitHub ready)

Ce dépôt contient une application Flutter prête à compiler sur GitHub Actions (APK) ou localement.

## But
Faire l'appel pour une association sportive, et envoyer **des SMS depuis le téléphone de l'enseignant** (utilise son forfait mobile — gratuit si forfait illimité).

## Personnalisation intégrée
Dans l'application, menu **Paramètres** :
- Nom de l'enseignant
- Horaire
- Lieu
- Template du message (placeholders: {prenom}, {date}, {enseignant}, {horaire}, {lieu})

## Procédure (pas besoin d'installer Flutter si tu utilises GitHub)
1. Crée un compte GitHub (gratuit).
2. Crée un nouveau dépôt et upload l'intégralité du dossier `mobile_flutter` (ou push via git).
3. Dans le dépôt, crée le dossier `.github/workflows` et ajoute `build_apk.yml` (déjà présent dans ce zip).
4. Va dans l'onglet "Actions" du dépôt → sélectionne "Build APK" → clique "Run workflow".
5. Après la réussite, va dans l'exécution et télécharge l'artefact `app-debug-apk` → installe sur ton téléphone.

## Notes Firebase (optionnel mais recommandé)
- Pour sauvegarder les élèves et l'historique, connecte-toi à un projet Firebase et ajoute `google-services.json` (Android) dans `android/app/` et configure `firebase_options.dart` si besoin.
- Si tu ne veux pas utiliser Firebase, l'app proposera d'insérer manuellement les élèves (démo) mais l'historique restera local (SharedPreferences).

## Sécurité & RGPD
- Demande l'accord des parents avant d'envoyer des SMS automatiques.
- Les numéros doivent être protégés dans ton projet Firebase.