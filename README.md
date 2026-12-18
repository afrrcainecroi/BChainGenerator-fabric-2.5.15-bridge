# BChainGenerator Fabric 2.5.15 — guida didattica

Questa guida accompagna lo studente dalla generazione di una rete Hyperledger Fabric alla prova di un servizio REST che legge e scrive valori sulla blockchain. L'obiettivo è imparare a predisporre e usare un servizio distribuito; non è necessario diventare esperti di tutti i meccanismi interni di Fabric.

Questo progetto utilizza tutte le funzionalità del framework DCSSF - Distributed Cooperative Systems Security Framework [open the dcssf portal](https://github.com/afrrcainecroi/dcssf-student).

La rete può essere configurata per un laboratorio su una sola macchina. Il progetto contempla anche scenari distribuiti: per Docker Swarm è indicata una rete overlay; per Kubernetes occorre seguire la procedura e i manifest specifici forniti dal progetto. I comandi qui sotto descrivono il flusso locale riportato nei materiali disponibili e non costituiscono una procedura verificata per Swarm o Kubernetes.

> **Attenzione:** la blockchain conserva dati e cronologia. Usare soltanto dati di laboratorio. Le chiavi, i certificati, i segreti JWT e le porte vanno configurati in modo adeguato prima di qualsiasi uso condiviso o esposto in rete.

## Che cosa si costruisce

Il generatore legge `generatore.json` e prepara i file necessari per una rete Fabric. La configurazione specifica:

- quante organizzazioni partecipano;
- quanti orderer vengono creati;
- quanti peer sono previsti per ogni organizzazione;
- quanti utenti sono previsti per peer;
- dominio, nome della rete, porte di base e versione Fabric;
- nome del canale e chaincode da distribuire.

In Fabric, le organizzazioni definiscono i domini amministrativi; i peer ospitano i ledger e partecipano all'esecuzione delle transazioni; gli orderer ordinano le transazioni e formano i blocchi. Il canale delimita il ledger condiviso dai partecipanti configurati. Per il laboratorio è sufficiente riconoscere questi ruoli per comprendere i passaggi: la configurazione generata e gli script del progetto determinano i dettagli operativi.

Il chaincode predefinito è `fabcar`, fornito in Go. L'interfaccia inclusa espone operazioni su classi e chiavi composte: una classe raggruppa record; una chiave può essere una sequenza di componenti; al valore associato si possono aggiungere, leggere o cancellare dati e richiedere la cronologia delle variazioni.

## Prerequisiti

- Linux con Docker Engine funzionante e autorizzazione a eseguire container.
- Immagine Docker `francoarcieri/dcssf:07.05` disponibile localmente.
- Guile e i moduli/librerie richiesti, forniti dall'immagine indicata.
- Gli script e i file del progetto presenti nella directory di lavoro.
- `curl` per provare le API REST.

Eseguire i comandi dalla radice del progetto. Prima di iniziare, leggere gli script che verranno lanciati e verificare che le porte configurate siano libere.

## 1. Scegliere la dimensione della rete

Aprire `generatore.json` e modificare i parametri necessari. Per esempio, la configurazione allegata prevede due organizzazioni, un orderer e un peer per organizzazione. I certificati sono generati secondo le impostazioni del progetto; la generazione al momento della definizione è una scelta di questa configurazione, non un requisito generale di Fabric.

Annotare le modifiche: il numero di peer e orderer cambia la topologia e le risorse necessarie. Non aumentare i nodi senza verificare le porte, i nomi e le dipendenze degli script generati.

## 2. Generare e avviare la rete locale

La generazione usa l'ambiente Guile dell'immagine del progetto. Durante la prima configurazione, se uno script va in timeout o la rete non si avvia e la blockchain non funziona, considera la configurazione incompleta: arresta i processi rimasti attivi, esegui `./clean-all.sh` per rimuovere gli artefatti generati e riparti dalla generazione. Prima controlla il contenuto dello script e assicurati che non ci siano dati da conservare.

```bash
./clean-all.sh
```

`clean-all.sh` può rimuovere artefatti creati in precedenza: usarlo solo dopo aver verificato cosa elimina e aver salvato eventuali dati da conservare.

Generare quindi i file della rete:

```bash
docker run --rm -it --net host \
  --volume "$PWD":/vapps \
  --user "$(id -u):$(id -g)" \
  -v "$(pwd)":/app -w /app \
  francoarcieri/dcssf:07.05 \
  /bin/bash -c "guile -c '(load-compiled \"generabc.go\")(main)'"
```

Completare la preparazione e creare gli artefatti del canale:

```bash
./create_network.sh
./generate-channel-artifacts.sh
```

Avviare i nodi generati:

```bash
for i in host*up.sh; do ./$i; done
```

Un peer deve unirsi al canale per partecipare al ledger. Eseguire lo script previsto dal progetto:

```bash
./join-channel.sh
```

Questi comandi sono riportati dal README e vanno interpretati secondo gli script generati per la configurazione scelta. Per sapere quali container siano stati creati e se risultino attivi, consultare l'output degli script e `docker ps`.

## 3. Distribuire il chaincode

Dopo l'avvio dei nodi e l'unione dei peer al canale, distribuire il chaincode:

```bash
./deploy-chaincode.sh
```

Lo script usa i parametri del generatore (nome, cartella e versione del chaincode). Attendere il completamento senza errori prima di avviare client o API REST. La presenza dei container non dimostra da sola che il chaincode sia stato approvato e reso utilizzabile sul canale.

### Riavvio dell'host dopo una configurazione riuscita

Se la rete è già stata creata e dopo un riavvio del PC host i nodi non sono attivi, **non eseguire `clean-all.sh` e non rigenerare la blockchain**. Riavvia i nodi già configurati e ricollega i peer al canale:

```bash
for i in host*up.sh; do ./$i; done
./join-channel.sh
```

Poi verifica il chaincode con una lettura `GetKV` su una classe e una chiave note, dalla shell Guile come descritto sotto. Esegui `./deploy-chaincode.sh` **solo se la prova mostra che il chaincode non è disponibile**. Se `GetKV` restituisce il valore atteso, non ridistribuirlo.

## 4. Provare le operazioni dal client Scheme

Il progetto include un client Scheme che richiama il bridge verso Fabric. Per aprire una shell Guile nel container, il README originale usa:

```bash
docker run --rm -it --net host --volume "$PWD":/vapps \
  francoarcieri/dcssf:07.05 \
  /bin/bash -c "cd /vapps; /bin/bash -i"
```

Nella shell del container, dalla directory `/vapps`, avviare Guile con i moduli locali:

```scheme
guile -L .
```

Esempio di sessione, ripreso dal client fornito:

```scheme
(use-modules (ice-9 rdelim) (ice-9 regex) (srfi srfi-1)
             (client-lisp client) (mtfa utils))

(mtfa-bc::Connect "Admin" "1" "0" "kvdevel" "kvdevel.com")
(mtfa-bc::AddKV "Admin" "TEST" #("a1" "a2" "a3") 12)
(mtfa-bc::AddKV "Admin" "TEST" #("a1" "a2" "a3" "a4") '(("a" . 12)))
(mtfa-bc::GetKeys "Admin" "TEST" "a1")
;; Le chiavi che iniziano con "aa" sono elencate così:
(mtfa-bc::GetKeys "Admin" "TEST" "aa")
(mtfa-bc::GetKV "Admin" "TEST" #("a1" "a2" "a3" "a4"))

;; Misura il tempo di 100 inserimenti con chiavi e valori casuali.
,time
 (do ((i 0 (+ i 1)))
     ((= i 100))
   (mtfa-bc::AddKV "Admin" "TEST"
                   (list->vector (list "aa" (mtfa-rand-string 20) "bbb"))
                   (mtfa-rand-ui)))

(mtfa-bc::Disconnect "Admin")
```

Qui `TEST` è la classe; il vettore è una chiave composta; il valore può essere un numero o una struttura Scheme. La chiamata di connessione usa organizzazione, peer, canale e dominio: i valori devono corrispondere alla rete generata. L'esempio non è un set di credenziali universale.

Una risposta di `GetKeys` contiene le chiavi composte trovate e un bookmark per la paginazione. Con 100 inserimenti, l'output è lungo; le chiavi sono vettori di tre componenti, per esempio `#("aa" "10030133774363341121" "bbb")`. Il valore centrale cambia a ogni inserimento casuale. Qui sotto è mostrata la forma, abbreviata:

```scheme
$6 = (("keys" . #(#("aa" "10030133774363341121" "bbb")
                   #("aa" "10064339022141488567" "bbb")
                   ...))
      ("bookmark" . ""))
```

Per uscire: se è in esecuzione `/va`, interrompilo con `Ctrl-C`; una volta tornati alla shell del container, digita `exit` per chiudere la shell. Se sei direttamente al prompt Guile, digita prima `,q` per uscire da Guile.

## 5. Avviare il servizio REST

Il server Scheme usa `api-server.conf`, la policy `api-server.ars`, il codice `api-server.scm` e i moduli di supporto. Dal terminale nella directory della rete:

```bash
docker run --rm -it --net host \
  --volume "$PWD":/vapps \
  --user "$(id -u):$(id -g)" -w /vapps \
  francoarcieri/dcssf:07.05 \
  /va api-server.conf
```

Il server resta in primo piano e si arresta con `Ctrl-C`. La configurazione allegata mette il listener sulla porta `32456`. In essa il listener è configurato su `0.0.0.0`, quindi può accettare connessioni dalle interfacce della macchina: per un laboratorio locale mantenere l'accesso confinato e non esporre la porta a reti non fidate.

Il codice del server si collega alla blockchain quando riceve le chiamate API e applica controlli JWT alle operazioni. Prima dell'uso, verificare la configurazione del segreto e delle autorizzazioni: il README originale non documenta la procedura di emissione del token né la gestione sicura dei segreti, quindi non inserire credenziali reali negli esempi o nel repository.

## 6. Chiamare le API con `curl`

Gli esempi inviano JSON all'endpoint `/api`. Il campo `value` può essere un oggetto JSON direttamente nel corpo della richiesta. Il server applica i controlli JWT configurati per ciascuna operazione.

Aggiungere un valore alla classe `AUTO`, sotto la chiave composta `fiat/lancia`:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"AddKV","class":"AUTO","key":["fiat","lancia"],"value":"fedra"}'
```

Aggiungere un valore strutturato. Il campo `value` contiene direttamente un oggetto JSON:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"AddKV","class":"AUTO","key":["fiat","lancia"],"value":{"k":"fedra","cil":2300,"speed":230.10}}'
```

Contare le chiavi che iniziano con `fiat` e visualizzarle:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"GetNumKeys","class":"AUTO","key":"fiat"}'

curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"GetKeys","class":"AUTO","key":"fiat"}'
```

### Dimostrare la storia completa di una chiave

La sequenza seguente riutilizza la stessa classe e la stessa chiave: inserisce un valore, lo aggiorna, lo cancella, ne inserisce uno nuovo e infine interroga la cronologia.

1. Inserimento iniziale:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"AddKV","class":"AUTO","key":["fiat","lancia"],"value":{"k":"fedra","cil":2300,"speed":230.10}}'
```

2. Aggiornamento della stessa chiave:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"AddKV","class":"AUTO","key":["fiat","lancia"],"value":{"k":"fedra","cil":2400,"speed":235.5}}'
```

3. Cancellazione del valore corrente:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"DelKV","class":"AUTO","key":["fiat","lancia"]}'
```

4. Nuovo inserimento sulla medesima chiave:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"AddKV","class":"AUTO","key":["fiat","lancia"],"value":{"k":"nuovo","cil":1600,"speed":210.0}}'
```

5. Lettura della cronologia:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"GetKeyHistory","class":"AUTO","key":["fiat","lancia"]}'
```

`GetKeyHistory` restituisce le variazioni disponibili per quella chiave, dalla più recente alla più remota. Esamina i dati della cronologia, gli identificativi di transazione, i timestamp e l’indicatore `isDelete` per distinguere scritture e cancellazione. `GetKV` serve invece a leggere il valore corrente, se presente. La risposta attesa per i quattro eventi dell'esempio è strutturalmente simile a questa (timestamp e identificativi cambiano a ogni esecuzione):

```json
{
  "success": true,
  "message": "Ok",
  "answer": [
    {"isDelete": false, "timestamp": "...", "txId": "...", "data": "{\"class\":\"AUTO\",\"key\":[\"fiat\",\"lancia\"],\"value\":{\"k\":\"nuovo\",\"cil\":1600,\"speed\":210}}"},
    {"isDelete": true, "timestamp": "...", "txId": "...", "data": ""},
    {"isDelete": false, "timestamp": "...", "txId": "...", "data": "{\"class\":\"AUTO\",\"key\":[\"fiat\",\"lancia\"],\"value\":{\"k\":\"fedra\",\"cil\":2400,\"speed\":235.5}}"},
    {"isDelete": false, "timestamp": "...", "txId": "...", "data": "{\"class\":\"AUTO\",\"key\":[\"fiat\",\"lancia\"],\"value\":{\"k\":\"fedra\",\"cil\":2300,\"speed\":230.1}}"}
  ]
}
```

L'evento più recente compare per primo: nuovo inserimento, cancellazione, aggiornamento e inserimento iniziale. Il campo `data` nelle entry di storia è una stringa contenente la rappresentazione JSON del comando registrato; ciò è distinto dal campo `value` dell'API REST, che nella richiesta e nella risposta `GetKV` è un oggetto JSON.

Eliminare il valore corrente associato alla chiave e visualizzare le classi usate:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"DelKV","class":"AUTO","key":["fiat","ferrari"]}'

curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"GetClasses"}'
```

Per verificare la storia, aggiungere un valore, modificarlo con una nuova `AddKV`, poi richiamare `GetKeyHistory`. Provare infine `GetKV` per distinguere il valore corrente dalla sequenza delle variazioni.

## Che cosa si impara

Al termine, lo studente dovrebbe saper:

1. modificare la topologia richiesta in `generatore.json`;
2. distinguere il ruolo di organizzazioni, peer, orderer e canale;
3. generare, avviare e collegare una rete Fabric locale seguendo gli script del progetto;
4. distribuire il chaincode predefinito;
5. invocare API REST per gestire classi, chiavi composte e valori;
6. leggere la storia delle variazioni associata a una chiave;
7. spiegare perché una rete locale didattica e un deployment multi-macchina richiedono configurazioni operative diverse.

## Arresto e pulizia

Arrestare il server REST con `Ctrl-C`. Per una rete già configurata, l'arresto o il riavvio dell'host non richiede una nuova generazione: al successivo avvio seguire la procedura **Riavvio dell'host dopo una configurazione riuscita**. Usare `clean-all.sh` per ripartire da zero soltanto in caso di prima configurazione fallita o quando si desidera deliberatamente eliminare gli artefatti della rete; controllare prima cosa rimuove e salvare eventuali dati da conservare.

## Esercizi

- Impostare due organizzazioni con un peer ciascuna e verificare quali file vengono generati.
- Aggiungere più valori sotto chiavi composte che iniziano con lo stesso prefisso e confrontare `GetNumKeys` e `GetKeys`.
- Aggiornare più volte uno stesso valore e interpretare `GetKV` e `GetKeyHistory`.
- Cancellare una chiave e osservare separatamente il valore corrente e la cronologia.
- Modificare il numero di peer e orderer e descrivere quali porte e script cambiano.
- Disegnare una topologia multi-macchina e identificare gli elementi da adattare prima di usare Swarm o Kubernetes. Non applicare in produzione gli esempi locali senza configurare rete, identità, TLS, segreti e policy.

