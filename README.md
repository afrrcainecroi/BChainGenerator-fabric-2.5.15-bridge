# BChainGenerator Hyperledger Fabric 2.5.15 — guida didattica

Questa guida accompagna lo studente dalla generazione di una rete Hyperledger Fabric alla prova di un servizio REST che legge e scrive valori sulla blockchain. L'obiettivo è imparare a predisporre e usare un servizio distribuito; non è necessario diventare esperti di tutti i meccanismi interni di Fabric.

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

Il README originale indica questa sequenza. La generazione usa l'ambiente Guile dell'immagine del progetto:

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
(mtfa-bc::GetKV "Admin" "TEST" #("a1" "a2" "a3" "a4"))
(mtfa-bc::Disconnect "Admin")
```

Qui `TEST` è la classe; il vettore è una chiave composta; il valore può essere un numero o una struttura Scheme. La chiamata di connessione usa organizzazione, peer, canale e dominio: i valori devono corrispondere alla rete generata. L'esempio non è un set di credenziali universale.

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

Gli esempi inviano JSON all'endpoint `/api`. Il corpo JSON è la parte da riutilizzare da browser o client JavaScript; in un'applicazione reale le chiamate che richiedono autorizzazione devono includere anche il token previsto dal server.

Aggiungere un valore alla classe `AUTO`, sotto la chiave composta `fiat/lancia`:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"AddKV","class":"AUTO","key":["fiat","lancia"],"value":"fedra"}'
```

Aggiungere un valore JSON. Nell'esempio il JSON interno è trasmesso come stringa nel campo `value`:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"AddKV","class":"AUTO","key":["fiat","ferrari"],"value":"{\"modello\":\"Dino 246 GT / GTS\",\"descrizione\":\"Esempio didattico\",\"motorizzazione\":\"V6 da 2.4 litri\"}"}'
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

Leggere il valore corrente e consultare le variazioni registrate per una chiave:

```bash
curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"GetKV","class":"AUTO","key":["fiat","ferrari"]}'

curl --location 'http://localhost:32456/api' \
  --header 'Content-Type: application/json' \
  --data '{"cmd":"GetKeyHistory","class":"AUTO","key":["fiat","ferrari"]}'
```

La risposta di `GetKeyHistory` è descritta negli esempi del progetto come ordinata dalla variazione più recente alla più remota. La cronologia consente di osservare le modifiche associate alla chiave; non equivale a una normale tabella relazionale modificabile senza storia.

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

## Modello dei dati esposto dal servizio

Ogni richiesta individua una **classe** tramite il campo JSON `class`. La classe raggruppa record in modo concettualmente simile a una tabella relazionale: per esempio, `AUTO` può raccogliere informazioni sulle automobili. L’analogia si ferma all’organizzazione dei dati: qui ogni record viene indirizzato con una chiave e non si definiscono righe e colonne SQL.

Un record è una coppia **chiave-valore**. La chiave può essere una singola stringa, per esempio `"codice"`, oppure un array ordinato di componenti, per esempio `["fiat", "ferrari"]`. L’array permette di organizzare le chiavi per livelli: `"fiat"` può identificare una famiglia e `"ferrari"` un elemento al suo interno. La ricerca per prefisso consente di elencare o contare chiavi che iniziano da un componente, come tutte quelle sotto `"fiat"`. Il valore può essere una stringa, un numero o una struttura JSON rappresentata dal formato accettato dall’interfaccia.

La stessa classe può quindi contenere coppie come `("codice", valore)` e `(["fiat", "ferrari"], valore)`. Questa flessibilità è utile per dati con percorsi gerarchici o identificatori composti; la struttura e il significato dei valori restano responsabilità dell’applicazione che li scrive e li legge.

## Servizi HTTP disponibili

Il server riceve richieste JSON su `POST /api` (gli esempi usano `http://localhost:32456/api`). Il campo `cmd` seleziona l’operazione. Le operazioni disponibili nel server allegato sono: `AddKV`, `GetKV`, `GetKeyHistory`, `DelKV`, `GetClasses`, `GetNumKeys` e `GetKeys`.

| Comando | Campi principali | Funzione |
|---|---|---|
| `AddKV` | `class`, `key`, `value` | Registra o aggiorna il valore associato alla chiave nella classe. Le successive scritture consentono di consultare le variazioni tramite `GetKeyHistory`. |
| `GetKV` | `class`, `key` | Legge il valore corrente associato alla chiave. |
| `GetKeyHistory` | `class`, `key` | Restituisce la storia delle variazioni del valore per quella chiave. Gli esempi del progetto riportano le variazioni dalla più recente alla meno recente. |
| `DelKV` | `class`, `key` | Elimina il valore corrente associato alla chiave. La cancellazione non va interpretata come cancellazione della storia già registrata nel ledger: verificare la semantica osservando la risposta e `GetKeyHistory`. |
| `GetClasses` | nessuno oltre a `cmd` | Elenca le classi utilizzate. |
| `GetNumKeys` | `class`, `key` | Conta le chiavi che corrispondono al prefisso indicato nella classe. |
| `GetKeys` | `class`, `key` | Elenca le chiavi corrispondenti al prefisso; il client supporta anche parametri di paginazione (`howmany` e `bookmark`). |

Esempio completo di richiesta per inserire un record:

```json
{
  "cmd": "AddKV",
  "class": "AUTO",
  "key": ["fiat", "lancia"],
  "value": "fedra"
}
```

Il server verifica la connessione alla blockchain e controlla il JWT per l’operazione richiesta, quindi restituisce una risposta JSON con l’esito e il risultato. Il token va passato secondo le regole del server e della configurazione; gli esempi `curl` essenziali del README originario omettono l’autenticazione, quindi valgono solo nell’ambiente di prova così configurato. Non esporre il listener o il segreto JWT a reti non fidate.

Un percorso didattico utile è: aggiungere una chiave, leggerne il valore, aggiungere una nuova versione dello stesso valore, consultare la storia, elencare le chiavi con prefisso e infine provare `DelKV`. In questo modo lo studente distingue il dato corrente dall’evoluzione registrata dal servizio.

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

Arrestare il server REST con `Ctrl-C`. Arrestare i nodi Fabric usando gli script di stop generati dal progetto, se presenti, e verificare i container con `docker ps`. Usare `clean-all.sh` soltanto quando si vuole rimuovere la rete e gli artefatti: controllare prima il contenuto dello script e salvare ciò che serve.

## Esercizi

- Impostare due organizzazioni con un peer ciascuna e verificare quali file vengono generati.
- Aggiungere più valori sotto chiavi composte che iniziano con lo stesso prefisso e confrontare `GetNumKeys` e `GetKeys`.
- Aggiornare più volte uno stesso valore e interpretare `GetKV` e `GetKeyHistory`.
- Cancellare una chiave e osservare separatamente il valore corrente e la cronologia.
- Modificare il numero di peer e orderer e descrivere quali porte e script cambiano.
- Disegnare una topologia multi-macchina e identificare gli elementi da adattare prima di usare Swarm o Kubernetes. Non applicare in produzione gli esempi locali senza configurare rete, identità, TLS, segreti e policy.

