# Agendo — app per il professionista

App mobile per Android e iPhone di [Agendo](https://agendoapp.it), la piattaforma di prenotazioni online per i professionisti italiani. Con l'app il professionista gestisce la propria agenda dallo smartphone.

## Funzioni

- **Agenda**: riepilogo della giornata, prossimi appuntamenti, prenotazioni da pagare, passate e annullate, raggruppate per giorno.
- **Calendario** (dalla 1.1): griglia del mese con gli appuntamenti di ogni giorno, colorati per servizio, e i giorni chiusi; tocca un giorno per vedere l'elenco. Richiede Agendo 1.22 o successivo sul server.
- **Servizi a giornata intera** (dalla 1.1): gli appuntamenti di tutto il giorno compaiono come "Giornata intera" e si spostano scegliendo solo il giorno.
- **Dettaglio prenotazione**: dati del cliente, risposte alle domande, note; chiamata, WhatsApp, email e videochiamata con un tocco.
- **Azioni**: sposta l'appuntamento scegliendo tra gli orari liberi (o tra i giorni liberi per i servizi a giornata intera), segna come pagata in sede, annulla, note interne.
- **Servizi**: attiva o disattiva i servizi prenotabili.
- **Chiusure**: chiudi l'agenda per ferie o assenze e riapri i giorni.
- **Account**: stato dell'abbonamento, condivisione del link della pagina di prenotazione, uscita con revoca del token.
- Le prenotazioni arrivate tramite assistente AI (server MCP di Agendo) sono contrassegnate.

## Accesso

- Con l'email e la password di Agendo: l'app crea un token personale per il telefono, salvato nel portachiavi (Keychain su iOS, Keystore su Android).
- Chi accede ad Agendo con Google crea un token nella propria area, in **App e assistenti AI**, e sceglie «Token» nella schermata di accesso.
- Uscendo dall'app il token viene revocato; i token si possono revocare in qualsiasi momento anche dal sito.

## Installazione

Scarica i file dall'ultima [release](https://github.com/Saturn3/agendo-app/releases/latest):

| File | Uso |
|---|---|
| `Agendo-vX-android.apk` | Installazione diretta su Android (consenti l'installazione da origini sconosciute). |
| `Agendo-vX-android.aab` | Pacchetto per la pubblicazione su Google Play. |
| `Agendo-vX-ios-unsigned.ipa` | Build iOS non firmata: va firmata con un account Apple Developer (Xcode, TestFlight) prima dell'installazione. |

Senza chiave di rilascio l'APK è firmato con la chiave di debug: funziona, ma per Google Play serve una chiave propria (vedi sotto).

## Sviluppo

Requisiti: Flutter 3.50 o successivo.

```bash
flutter pub get
flutter run            # dispositivo o emulatore
flutter analyze
flutter test
```

L'app usa l'[API REST di Agendo](https://agendoapp.it/sviluppatori) (`/api/v1`, specifica [OpenAPI](https://agendoapp.it/api/v1/openapi)). Il server predefinito è `https://agendoapp.it`; per un'installazione diversa si cambia l'indirizzo nella sezione «Server» della schermata di accesso.

```
lib/
  api.dart              client dell'API REST
  session.dart          accesso e token nel portachiavi
  format.dart           colori, date, componenti comuni
  screens/              accesso, agenda, prenotazione, servizi, chiusure, account
```

## Build e release

Il workflow `.github/workflows/release.yml` esegue analisi e test a ogni pull request; a ogni tag `v*` compila APK e AAB Android (Ubuntu) e l'IPA iOS non firmato (macOS) e li allega alla release.

```bash
git tag v1.0.1 && git push origin v1.0.1
```

Per firmare l'app Android con una chiave propria aggiungi nei secret del repository `ANDROID_KEYSTORE_BASE64` (il file `.jks` in base64), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` e `ANDROID_KEY_PASSWORD`. In locale si usa `android/key.properties` (escluso da git).

Identificativo dell'app: `it.agendoapp.app`.

## Assistenti AI

Agendo ha anche un server MCP (`https://agendoapp.it/mcp`) per ChatGPT, Claude e Perplexity: un cliente può prenotare indicando il professionista e la data e l'ora preferite, e il professionista può gestire l'agenda con il proprio token. Istruzioni nella [documentazione](https://agendoapp.it/sviluppatori).

## Titolare

Agendo è un servizio di Acidsoft srl ([www.acidsoft.net](https://www.acidsoft.net)). Vedi [LICENSE](LICENSE).
