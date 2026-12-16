
1. Creazione della rete
   - Non serve crearla se non si usa swarm e quindi NON SERVE CREARLA
     - docker network create kvdevel
       - (Nota: se su macchine diverse usi Docker Swarm, il comando sarebbe docker network create --driver overlay kvdevel, ma per un test locale su singolo nodo il comando base va benissimo).


2. Creazione della blockchain
   1. Pulisci tutto
```bash
./clean-all.sh
```
   2. Edit di generatore.json per indicare quante org, quanti orderer, quanti peer per org, quanti user per peer
   3. esegui il codice di generazione
```bash
docker run --rm -it --net host --volume "$PWD":/vapps --user $(id -u):$(id -g) -v $(pwd):/app -w /app francoarcieri/dcssf:07.05 /bin/bash -c "guile -c '(load-compiled \"generabc.go\")(main)'"
```
   1. Per completare la creazione dell'infrastruttura, eseguire
```bash
./create_network.sh
./generate-channel-artifacts.sh
```
   1. Per attivare le org, orderer, peer
```bash
for i in host*up.sh; do ./$i; done
```
   1. Per collegare i peer tra di loro
```bash
./join-channel.sh
```
   1. Per pubblicare il chaincode
```bash
./deploy-chaincode.sh
```
   1. Per provare
      1. esegui docker
```bash
docker run --rm -it --net host --volume "$PWD":/vapps francoarcieri/dcssf:07.05 /bin/bash -c "cd /vapps; /bin/bash -i"
```
      1. nella cartella /vapps
      2. guile -L .
```guile
(use-modules (ice-9 rdelim) (ice-9 regex) (srfi srfi-1)(client-lisp client)(mtfa utils))
(mtfa-bc::Connect "Admin" "1" "0" "kvdevel" "kvdevel.com")
(mtfa-bc::AddKV "Admin" "TEST" #("a1" "a2" "a3") 12)
(mtfa-bc::AddKV "Admin" "TEST" #("a1" "a2" "a3" "a4") '(("a" . 12)))
(mtfa-bc::GetKeys "Admin" "TEST" "a1")
(mtfa-bc::GetKV "Admin" "TEST" #("a1" "a2" "a3" "a4"))
,time (repeat 100 (mtfa-bc::AddKV "Admin" "TEST" (list->vector (list "aa" (mtfa-rand-string 20) "bbb")) (mtfa-rand-ui)))
(mtfa-bc::GetKeys "Admin" "TEST" "aa")
(mtfa-bc::Disconnect "Admin")
```

# Ok, ora la sezione per far partire il server
- stessa cartella da dove sono stati fatti partire i nodi della blockchain
- file necessari (non modificare nessun file)
  - api-server.conf
  - api-server.ars
  - api-server.scm
  - api-server.json
  - newarch-utils.scm
- comando docker per eseguire il server in modalità interattiva (significa che lo stoppi con CTRL-C)
```bash
docker run --rm -it --net host --volume "$PWD":/vapps --user $(id -u):$(id -g) -w /vapps francoarcieri/dcssf:07.05 /va api-server.conf
```
- e poi, un pochino di prove tramite curl che andrà sostituito con un browser e un codice javascript o similari
- Nota Bene: la parte di interesse da utilizzare in javascript è il JSON che segue l'opzione --data '
```bash
# Inserisce nella classe "AUTO", con chiave fiat,lancia, il valore "fedra"
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{"cmd": "AddKV","class": "AUTO","key": ["fiat", "lancia"],"value": "fedra"}'
#
# Inserisce nella classe "AUTO", con chiave fiat,ferrari, il valore strutturato in JSON 
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{"cmd": "AddKV","class": "AUTO","key": ["fiat", "ferrari"],"value": "{\"modello\": \"Dino 246 GT / GTS\", \"descrizione\": \"Considerata una pietra miliare del design (firmato Pininfarina) e della dinamica di guida\", \"motorizzazione\": \"motore V6 da 2.4 litri\"}"}'
#
# Quante sono le chiavi multiple, nella classe AUTO, che iniziano per fiat?
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{
    "cmd": "GetNumKeys",
    "class": "AUTO",
    "key": "fiat"
}'
#
# Quali sono le chiavi multiple, nella classe AUTO, che iniziano per fiat?
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{
    "cmd": "GetKeys",
    "class": "AUTO",
    "key": "fiat"
}'
#
# Elimina dalla classe "AUTO", con chiave fiat,ferrari, il valore associato
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{
    "cmd": "DelKV",
    "class": "AUTO",
    "key": ["fiat", "ferrari"]
}'
#
#Ora ovviamente se rifacessi la GetKeys, fornirebbe una chiave in meno
#
#Aggiungiamo una nuova ferrari
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{
    "cmd": "AddKV",
    "class": "AUTO",
    "key": ["fiat", "ferrari"],
    "value": "{\"modello\": \"Fiat Dino\", \"descrizione\": \"Fiat Dino: Nata dalla collaborazione tra Fiat e Ferrari per omologare il motore V6 per la Formula 2\", \"versioni\": [\"Coupé\", \"Spider\"]}"
}'
#
#E ora, quante variazioni ha subito la chiave ["fiat", "ferrari"]?
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{
    "cmd": "GetKeyHistory",
    "class": "AUTO",
    "key": ["fiat", "ferrari"]
}'
#La risposta è ordinata dalla variazione più recente alla meno recente
#
# Che valore è associato alla chiave multipla ["fiat", "ferrari"]?
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{
    "cmd": "GetKV",
    "class": "AUTO",
    "key": ["fiat", "ferrari"]
}'
#
# E, infine, quali classi (che sarebbero la cosa più vicina alle tabelle del relazionale) sonons tate utilizzare?
curl --location 'http://localhost:32456/api' \
--header 'Content-Type: application/json' \
--data '{
    "cmd": "GetClasses"
}'
```
