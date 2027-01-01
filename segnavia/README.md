# Segnavia

App per iPhone (iOS 17 o successivo) che registra la strada che fai con il GPS, la salva e ti aiuta a ripercorrerla.

## Come si usa

1. **Registra percorso**: consenti la posizione «Mentre usi l'app» e cammina. Puoi bloccare lo schermo: la registrazione continua.
2. **Pausa / Continua** se ti fermi. La strada fatta durante la pausa non viene contata.
3. **Fine → Salva**: dai un nome al percorso, oppure tieni quello proposto.
4. Nella scheda **Percorsi** aprine uno e scegli:
   - **Ripercorri dalla partenza**, per rifare la stessa strada;
   - **Torna indietro alla partenza**, per tornare sui tuoi passi.

   Una freccia indica dove andare. Se ti allontani più di circa 30 metri dalla linea, l'app ti avvisa e punta al tratto più vicino.

Dal menu in alto a destra di un percorso puoi rinominarlo, eliminarlo o esportarlo in GPX.

## Installarla sul telefono

### Con un Mac

1. Installa Xcode 16 o successivo dall'App Store e apri `Segnavia.xcodeproj`.
2. Collega l'iPhone con il cavo e sceglilo in alto come destinazione.
3. Seleziona il progetto, poi il target *Segnavia* → *Signing & Capabilities*: scegli il tuo Apple ID come *Team* e cambia il *Bundle Identifier* in qualcosa di solo tuo, per esempio `it.tuonome.segnavia`.
4. Sull'iPhone attiva *Impostazioni → Privacy e sicurezza → Modalità sviluppatore*.
5. Premi ▶. La prima volta autorizza il tuo Apple ID in *Impostazioni → Generali → VPN e gestione dispositivi*.

### Senza un Mac

GitHub compila l'app a ogni modifica. In *Actions → Segnavia*, apri l'ultima esecuzione riuscita e scarica `Segnavia-ipa`. Il file non è firmato: per installarlo serve un programma come Sideloadly (Windows), che lo firma con il tuo Apple ID. È un programma di terzi: valuta se usare un Apple ID secondario.

Con un Apple ID gratuito l'app scade dopo 7 giorni e va reinstallata sopra la precedente, senza eliminarla, per non perdere i percorsi. Con l'Apple Developer Program (a pagamento) dura un anno e si può pubblicare sull'App Store.

## Da sapere

- La guida con la freccia funziona con l'app aperta; lo schermo resta acceso da solo.
- Senza internet la linea e la freccia funzionano, ma lo sfondo della mappa può mancare.
- Chiudere l'app dal selettore ferma la registrazione. Quello che hai già percorso resta salvo: riapri e premi **Continua**.
- I percorsi restano sul telefono. Nessun account, nessun server.

## Com'è fatta

| Cartella | Contenuto |
| --- | --- |
| `Segnavia/Core` | Filtro dei punti GPS, diario di registrazione, archivio, guida, GPX |
| `Segnavia/Models` | Collegamento con il GPS e stato delle schermate |
| `Segnavia/Views` | Schermate SwiftUI |
| `SegnaviaTests` | Prove della logica |
| `SegnaviaUITests` | Una passeggiata completa con GPS simulato |
