# Agendo — app per il professionista

App mobile per Android e iPhone di [Agendo](https://agendoapp.it), la piattaforma di prenotazioni online per i professionisti italiani. Con l'app il professionista gestisce la propria agenda dallo smartphone.

## Claude plugin and MCP server

This repository is also the Agendo plugin for Claude: `.claude-plugin/plugin.json` is the manifest and `.mcp.json` holds the server address.

Agendo (https://agendoapp.it) is an online booking platform for Italian professionals such as psychologists, physiotherapists, nutritionists, coaches and consultants. This plugin connects Claude to the Agendo MCP server at `https://agendoapp.it/mcp`.

It works in two ways:

- Without a token, Claude can find a professional, read their services and free times, and book an appointment for you.
- With a professional's personal token (Agendo › Impostazioni › App e assistenti AI), Claude can also read and manage that professional's own agenda. The token can be revoked at any time from the same page.

### What the tools can do

Most tools only read data. The 8 tools below change data or have effects outside Claude: they can **send** emails, **delete** (cancel) bookings and days off, **publish** or hide services, record **payments** and **change access** to booking times. Their descriptions on the server start with "WRITE ACTION" and they are marked as not read-only (cancel and remove are also marked destructive), so Claude asks you to confirm before using them.

#### Tools that send, publish, delete, pay or change access

| Tool | Token | What it does |
|---|---|---|
| `book_appointment` | No | Creates a real booking and **sends** emails: a confirmation to the client, with a link to manage or cancel it, and a notification to the professional. It adds the event to the professional's connected calendar. If the professional turned them on, a reminder and a follow-up message (email or WhatsApp Business) are **sent** later. For paid services it may return a payment link: the tool does **not** pay. The client pays only if they open the link and pay with SumUp, PayPal or Satispay. |
| `cancel_appointment` | Yes | **Cancels (deletes)** a booking, **sends** a cancellation email to the client and removes the calendar event. It does not refund payments. |
| `reschedule_appointment` | Yes | Moves a booking to a new time, **sends** the updated invitation to the client and updates the calendar event. |
| `mark_appointment_paid` | Yes | Records that the client **paid** on site. It does not charge any card or move money. If the professional turned on automatic invoicing, the invoice is issued. |
| `set_service_active` | Yes | **Publishes** a service on the professional's public booking page or hides it, which **changes who can book** it. |
| `add_closure` | Yes | Adds days off or special working hours, which **changes the times clients can book**. Existing bookings are not cancelled. |
| `remove_closure` | Yes | **Deletes** a day off or special-hours entry, which reopens those times to bookings. |
| `set_appointment_notes` | Yes | Overwrites the private notes on a booking. Nothing is sent to the client. |

No tool sends SMS, publishes social posts, charges or refunds payments, or changes user accounts, passwords or tokens. WhatsApp messages are never sent directly by a tool: only the professional's own reminders after a booking, if turned on.

#### Read-only tools

| Tool | Token | What it does |
|---|---|---|
| `search_professionals` | No | Finds professionals by name, profession, city or service. |
| `get_professional` | No | Reads a professional's profile, services, prices, booking rules and privacy notice link. |
| `get_availability` | No | Lists free times for a service, up to 14 days. |
| `find_nearest_slots` | No | Checks a preferred time and lists the nearest free times. |
| `get_my_account` | Yes | Reads the professional's account and subscription status. |
| `get_agenda_summary` | Yes | Reads today's appointments, the next appointment and monthly totals. |
| `list_my_appointments` | Yes | Lists the professional's bookings. |
| `get_appointment` | Yes | Reads one booking in full, including answers and notes. |
| `get_free_slots` | Yes | Lists free times on a date, for moving a booking. |
| `list_my_services` | Yes | Lists the professional's services. |
| `list_closures` | Yes | Lists upcoming days off and special hours. |

### Privacy

Before booking, Claude must show the professional's privacy notice and get your explicit acceptance. Bookings for minors are possible only from the web page. With a token, the client data Claude reads is passed to Anthropic. Agendo privacy policy: https://agendoapp.it/privacy. Terms: https://agendoapp.it/termini.

### Support

Documentation: https://agendoapp.it/sviluppatori. Support: support@agendoapp.it. Publisher: ACIDSOFT S.R.L.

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
