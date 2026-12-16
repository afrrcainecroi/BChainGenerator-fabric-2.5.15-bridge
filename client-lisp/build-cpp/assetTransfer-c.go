package main

import "C"

import (
	"crypto/x509"
	b64 "encoding/base64"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"time"

	"github.com/hyperledger/fabric-gateway/pkg/client"
	"github.com/hyperledger/fabric-gateway/pkg/identity"
	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials"
)

type CmdAddKV struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
	Value     string   `json:"value"`
}
type RemoteCmdAddKV struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
	Value     string   `json:"value"`
}
type AnsAddKV struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}
type RemoteAnsAddKV struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}

// HistoryQueryResult structure used for returning result of history query
type StructKeyHistory struct {
	Data      string    `json:"data"`
	TxId      string    `json:"txId"`
	Timestamp time.Time `json:"timestamp"`
	IsDelete  bool      `json:"isDelete"`
}
type AnsGetKeyHistory struct {
	VData     []StructKeyHistory `json:"vdata"`
	Result    bool               `json:"result" default:"false"`
	Msg       string             `json:"msg" default:""`
	TxId      string             `json:"txid" default:""`
	ChannelId string             `json:"channelid" default:""`
}

type CmdGetKeyHistory struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}

type RemoteAnsGetKeyHistory struct {
	VData     []StructKeyHistory `json:"vdata"`
	Result    bool               `json:"result" default:"false"`
	Msg       string             `json:"msg" default:""`
	TxId      string             `json:"txid" default:""`
	ChannelId string             `json:"channelid" default:""`
}

type RemoteCmdGetKeyHistory struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}

type CmdGetKV struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}
type RemoteCmdGetKV struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}
type AnsGetKV struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	Value     string `json:"value"`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}
type RemoteAnsGetKV struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	Value     string `json:"value"`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}

type CmdDelKV struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}
type RemoteCmdDelKV struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}
type AnsDelKV struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}
type RemoteAnsDelKV struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}

type CmdGetTxData struct {
	Requester string `json:"requester"`
	TxId      string `json:"txid"`
	ChannelId string `json:"channelid"`
}
type AnsGetTxData struct {
	Result bool   `json:"result" default:"false"`
	Msg    string `json:"msg" default:""`
}

type CmdGetKeys struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
	HowMany   int32    `json:"howmany" default:"1024"`
	Bookmark  string   `json:"bookmark" default:""`
}
type RemoteCmdGetKeys struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
	HowMany   int32    `json:"howmany" default:"1024"`
	Bookmark  string   `json:"bookmark" default:""`
}
type AnsGetKeys struct {
	Result    bool       `json:"result" default:"false"`
	Msg       string     `json:"msg" default:""`
	VKeys     [][]string `json:"vkeys"`
	Bookmark  string     `json:"bookmark"`
	TxId      string     `json:"txid" default:""`
	ChannelId string     `json:"channelid" default:""`
}
type RemoteAnsGetKeys struct {
	Result    bool       `json:"result" default:"false"`
	Msg       string     `json:"msg" default:""`
	VKeys     [][]string `json:"vkeys"`
	Bookmark  string     `json:"bookmark"`
	TxId      string     `json:"txid" default:""`
	ChannelId string     `json:"channelid" default:""`
}

type CmdGetNumKeys struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}
type RemoteCmdGetNumKeys struct {
	Requester string   `json:"requester"`
	Class     string   `json:"class"`
	Key       []string `json:"key"`
}

type AnsGetNumKeys struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	NumKeys   int32  `json:"numkeys"`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}
type RemoteAnsGetNumKeys struct {
	Result    bool   `json:"result" default:"false"`
	Msg       string `json:"msg" default:""`
	NumKeys   int32  `json:"numkeys"`
	TxId      string `json:"txid" default:""`
	ChannelId string `json:"channelid" default:""`
}

type CmdGetClasses struct {
	Requester string `json:"requester"`
}
type RemoteCmdGetClasses struct {
	Requester string `json:"requester"`
}

type AnsGetClasses struct {
	Result    bool     `json:"result" default:"false"`
	Msg       string   `json:"msg" default:""`
	Classes   []string `json:"classes"`
	TxId      string   `json:"txid" default:""`
	ChannelId string   `json:"channelid" default:""`
}
type RemoteAnsGetClasses struct {
	Result    bool     `json:"result" default:"false"`
	Msg       string   `json:"msg" default:""`
	Classes   []string `json:"classes"`
	TxId      string   `json:"txid" default:""`
	ChannelId string   `json:"channelid" default:""`
}

type ReqConnect struct {
	Requester string `json:"requester"` // Es: "franco"
	OrgId     string `json:"orgid"`     // Es: "1"
	PeerId    string `json:"peerid"`    // Es: "0"
	Channel   string `json:"channel"`   // Es: "kvdevel"
	Domain    string `json:"domain"`    // Es: "kvdevel.com"
}

type AnsConnect struct {
	Result bool   `json:"result" default:"false"`
	Msg    string `json:"msg" default:""`
}

type CmdCloseConnect struct {
	Requester string `json:"requester"`
}
type RemoteCmdCloseConnect struct {
	Requester string `json:"requester"`
}
type AnsCloseConnect struct {
	Result bool   `json:"result" default:"false"`
	Msg    string `json:"msg" default:""`
}

//	type Connection struct {
//		contract *gateway.Contract
//		gw       *gateway.Gateway
//	}
//
// --- CONNESSIONE GLOBALE ---
type Connection struct {
	contract *client.Contract
	gw       *client.Gateway
	grpcConn *grpc.ClientConn // Necessario per chiudere pulitamente il socket gRPC
}

var (
	connection Connection
	connected  bool = false
)

func vbtocs(vb []byte) *C.char {
	return C.CString(string(vb))
}
func cstovb(cs *C.char) []byte {
	return []byte(C.GoString(cs))
}

func returnErrorConnect(ans *AnsConnect, msg string) *C.char {
	ans.Result = false
	ans.Msg = msg
	b, _ := json.Marshal(ans)
	return vbtocs(b)
}

//export Connect
func Connect(data *C.char) *C.char {
	cmd := new(ReqConnect)
	ans := new(AnsConnect)

	if connected {
		ans.Result = true
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err := json.Unmarshal(cstovb(data), cmd)
	if err != nil {
		return returnErrorConnect(ans, "Unmarshal failed: "+err.Error())
	}

	// 1. Calcolo dinamico dell'endpoint e della porta
	// Trasformiamo le stringhe in interi per il calcolo matematico dei porti
	var oID, pID int
	fmt.Sscanf(cmd.OrgId, "%d", &oID)
	fmt.Sscanf(cmd.PeerId, "%d", &pID)

	// Esempio: Org 1, Peer 0 -> 7051; Org 2, Peer 0 -> 7151
	portNum := 7051 + ((oID - 1) * 100) + pID
	peerEndpoint := fmt.Sprintf("peer%s.org%s.%s:%d", cmd.PeerId, cmd.OrgId, cmd.Domain, portNum)

	mspID := fmt.Sprintf("Org%sMSP", cmd.OrgId)
	userName := fmt.Sprintf("%s@org%s.%s", cmd.Requester, cmd.OrgId, cmd.Domain)
	peerName := fmt.Sprintf("peer%s.org%s.%s", cmd.PeerId, cmd.OrgId, cmd.Domain)

	// 2. Costruzione dei percorsi dinamici (Allineati al file system)
	cryptoPath := filepath.Join("crypto-config", "peerOrganizations", "org"+cmd.OrgId+"."+cmd.Domain)

	// Percorso Utente (es: .../users/Admin@org1.kvdevel.com/...)
	userMspPath := filepath.Join(cryptoPath, "users", userName, "msp")

	// CORREZIONE 1: Il file del certificato si chiama "client.crt", non "nomeutente-cert.pem"
	certPath := filepath.Join(userMspPath, "signcerts", "client.crt")

	// Il keystore va bene perché hai già usato la logica che legge il primo file nella cartella,
	// intercettando automaticamente "client.key" (o qualsiasi altro nome abbia la chiave privata).
	keyDir := filepath.Join(userMspPath, "keystore")

	// CORREZIONE 2 (Verifica): Il TLS del peer si chiama "ca.crt", questo era già corretto nel tuo codice
	// rispetto al tuo albero (es: peers/peer0.org2.kvdevel.com/tls/ca.crt), lo lascio identico per conferma.
	tlsCertPath := filepath.Join(cryptoPath, "peers", peerName, "tls", "ca.crt")

	// --- Logica di connessione Gateway (Semplificata SDK 2.5) ---

	// Certificato Identità
	certPEM, err := os.ReadFile(filepath.Clean(certPath))
	if err != nil {
		return returnErrorConnect(ans, "Cert read error: "+err.Error())
	}
	certificate, err := identity.CertificateFromPEM(certPEM)
	if err != nil {
		return returnErrorConnect(ans, "Cert parse error: "+err.Error())
	}

	id, err := identity.NewX509Identity(mspID, certificate)
	if err != nil {
		return returnErrorConnect(ans, "Identity error: "+err.Error())
	}

	// Chiave Privata Signer
	files, err := os.ReadDir(keyDir)
	if err != nil || len(files) == 0 {
		return returnErrorConnect(ans, "Keystore empty")
	}
	keyPEM, err := os.ReadFile(filepath.Join(keyDir, files[0].Name()))
	if err != nil {
		return returnErrorConnect(ans, "Key read error: "+err.Error())
	}

	// Decodifica il blocco PEM
	block, _ := pem.Decode(keyPEM)
	if block == nil {
		return returnErrorConnect(ans, "Key parse error: failed to decode PEM block")
	}

	var privateKey interface{}
	var errParse error

	// 1. Tenta prima il parsing standard PKCS#8
	privateKey, errParse = x509.ParsePKCS8PrivateKey(block.Bytes)
	if errParse != nil {
		// 2. Se fallisce, esegue il fallback al formato EC Private Key (come richiesto dall'errore)
		privateKey, errParse = x509.ParseECPrivateKey(block.Bytes)
		if errParse != nil {
			return returnErrorConnect(ans, "Key parse fallback error: "+errParse.Error())
		}
	}

	sign, err := identity.NewPrivateKeySign(privateKey)
	if err != nil {
		return returnErrorConnect(ans, "Signer error: "+err.Error())
	}

	// Connessione gRPC
	tlsRootCert, err := os.ReadFile(filepath.Clean(tlsCertPath))
	if err != nil {
		return returnErrorConnect(ans, "TLS cert error: "+err.Error())
	}

	cp := x509.NewCertPool()
	cp.AppendCertsFromPEM(tlsRootCert)

	grpcConn, err := grpc.Dial(peerEndpoint, grpc.WithTransportCredentials(credentials.NewClientTLSFromCert(cp, "")))
	if err != nil {
		return returnErrorConnect(ans, "gRPC dial error: "+err.Error())
	}

	gw, err := client.Connect(
		id,
		client.WithSign(sign),
		client.WithClientConnection(grpcConn),
	)
	if err != nil {
		grpcConn.Close()
		return returnErrorConnect(ans, "Gateway connection error: "+err.Error())
	}

	connection.contract = gw.GetNetwork(cmd.Channel).GetContract("fabcar")
	connection.gw = gw
	connection.grpcConn = grpcConn
	connected = true

	ans.Result = true
	b, _ := json.Marshal(ans)
	return vbtocs(b)
}

//export CloseConnection
func CloseConnection(data *C.char) *C.char {
	ans := new(AnsCloseConnect)
	if !connected {
		ans.Result = false
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	connection.gw.Close()
	connection.grpcConn.Close() // Chiusura esplicita del socket gRPC
	connected = false
	ans.Result = true
	b, _ := json.Marshal(ans)
	return vbtocs(b)
}

//export Check
func Check(data *C.char) *C.char {
	if !connected {
		return C.CString("Not connected")
	}
	// Usiamo EvaluateTransaction per chiamate di sola lettura (query)
	result, err := connection.contract.EvaluateTransaction("Check", C.GoString(data))
	if err != nil {
		return C.CString("Error: " + err.Error())
	}
	log.Printf("Got: %v\n", string(result))
	return C.CString(string(result))
}

//export AddKV
func AddKV(req *C.char) *C.char {
	cmd := new(CmdAddKV)
	ans := new(AnsAddKV)

	if !connected {
		ans.Result = false
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err := json.Unmarshal(cstovb(req), cmd)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed getting command: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	rcmd := new(RemoteCmdAddKV)
	rans := new(RemoteAnsAddKV)
	rcmd.Requester = cmd.Requester
	rcmd.Class = cmd.Class
	rcmd.Key = cmd.Key
	rcmd.Value = cmd.Value

	b, _ := json.Marshal(rcmd)
	// Usiamo SubmitTransaction per operazioni di Scrittura (Invoke)
	result, err := connection.contract.SubmitTransaction("AddKV", string(b))
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to submit transaction: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err = json.Unmarshal(result, rans)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to unmarshal result: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	ans.Msg = rans.Msg
	ans.Result = rans.Result
	ans.ChannelId = rans.ChannelId
	ans.TxId = rans.TxId
	b, _ = json.Marshal(ans)
	return vbtocs(b)
}

//export GetKV
func GetKV(req *C.char) *C.char {
	cmd := new(CmdGetKV)
	ans := new(AnsGetKV)

	if !connected {
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err := json.Unmarshal(cstovb(req), cmd)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed getting command: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	rcmd := new(RemoteCmdGetKV)
	rans := new(RemoteAnsGetKV)
	rcmd.Requester = cmd.Requester
	rcmd.Class = cmd.Class
	rcmd.Key = cmd.Key

	b, _ := json.Marshal(rcmd)
	// EvaluateTransaction per sola lettura
	result, err := connection.contract.EvaluateTransaction("GetKV", string(b))
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to evaluate transaction: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err = json.Unmarshal(result, rans)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to unmarshal result: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	ans.Msg = rans.Msg
	ans.Result = rans.Result
	ans.Value = rans.Value
	ans.ChannelId = rans.ChannelId
	ans.TxId = rans.TxId
	b, _ = json.Marshal(ans)
	return vbtocs(b)
}

//export GetKeyHistory
func GetKeyHistory(req *C.char) *C.char {
	cmd := new(CmdGetKeyHistory)
	ans := new(AnsGetKeyHistory)

	if !connected {
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err := json.Unmarshal(cstovb(req), cmd)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed getting command: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	rcmd := new(RemoteCmdGetKeyHistory)
	rans := new(RemoteAnsGetKeyHistory)
	rcmd.Requester = cmd.Requester
	rcmd.Class = cmd.Class
	rcmd.Key = cmd.Key

	b, _ := json.Marshal(rcmd)
	result, err := connection.contract.EvaluateTransaction("GetKeyHistory", string(b))
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to evaluate transaction: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err = json.Unmarshal(result, rans)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to unmarshal result: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	ans.Msg = rans.Msg
	ans.Result = rans.Result
	ans.VData = rans.VData
	ans.ChannelId = rans.ChannelId
	ans.TxId = rans.TxId
	b, _ = json.Marshal(ans)
	return vbtocs(b)
}

//export DelKV
func DelKV(req *C.char) *C.char {
	cmd := new(CmdDelKV)
	ans := new(AnsDelKV)

	if !connected {
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err := json.Unmarshal(cstovb(req), cmd)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed getting command: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	rcmd := new(RemoteCmdDelKV)
	rans := new(RemoteAnsDelKV)
	rcmd.Requester = cmd.Requester
	rcmd.Class = cmd.Class
	rcmd.Key = cmd.Key

	b, _ := json.Marshal(rcmd)
	result, err := connection.contract.SubmitTransaction("DelKV", string(b))
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to submit transaction: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err = json.Unmarshal(result, rans)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to unmarshal result: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	ans.Msg = rans.Msg
	ans.Result = rans.Result
	ans.ChannelId = rans.ChannelId
	ans.TxId = rans.TxId
	b, _ = json.Marshal(ans)
	return vbtocs(b)
}

//export GetKeys
func GetKeys(data *C.char) *C.char {
	cmd := new(CmdGetKeys)
	ans := new(AnsGetKeys)

	if !connected {
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err := json.Unmarshal(cstovb(data), cmd)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed getting command: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	rcmd := new(RemoteCmdGetKeys)
	rans := new(RemoteAnsGetKeys)
	if len(cmd.Bookmark) == 0 {
		rcmd.Bookmark = cmd.Bookmark
	} else {
		bDec, _ := b64.StdEncoding.DecodeString(cmd.Bookmark)
		rcmd.Bookmark = string(bDec)
	}

	rcmd.HowMany = cmd.HowMany
	rcmd.Key = cmd.Key
	rcmd.Requester = cmd.Requester
	rcmd.Class = cmd.Class

	b, _ := json.Marshal(rcmd)
	result, err := connection.contract.EvaluateTransaction("GetKeys", string(b))
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to evaluate transaction: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err = json.Unmarshal(result, rans)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to unmarshal result: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	ans.Msg = rans.Msg
	ans.Result = rans.Result
	ans.VKeys = rans.VKeys
	if len(rans.Bookmark) == 0 {
		ans.Bookmark = rans.Bookmark
	} else {
		ans.Bookmark = b64.StdEncoding.EncodeToString([]byte(rans.Bookmark))
	}
	ans.ChannelId = rans.ChannelId
	ans.TxId = rans.TxId
	b, _ = json.Marshal(ans)
	return vbtocs(b)
}

//export GetNumKeys
func GetNumKeys(data *C.char) *C.char {
	cmd := new(CmdGetNumKeys)
	ans := new(AnsGetNumKeys)

	if !connected {
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err := json.Unmarshal(cstovb(data), cmd)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed getting command: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	rcmd := new(RemoteCmdGetNumKeys)
	rans := new(RemoteAnsGetNumKeys)
	rcmd.Class = cmd.Class
	rcmd.Key = cmd.Key
	rcmd.Requester = cmd.Requester

	b, _ := json.Marshal(rcmd)
	result, err := connection.contract.EvaluateTransaction("GetNumKeys", string(b))
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to evaluate transaction: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err = json.Unmarshal(result, rans)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to unmarshal result: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	ans.Msg = rans.Msg
	ans.Result = rans.Result
	ans.NumKeys = rans.NumKeys
	ans.ChannelId = rans.ChannelId
	ans.TxId = rans.TxId
	b, _ = json.Marshal(ans)
	return vbtocs(b)
}

//export GetClasses
func GetClasses() *C.char {
	// Dato che l'header C si aspetta una firma senza parametri, creo io un payload vuoto o fittizio
	// se il tuo chaincode se lo aspetta.
	cmd := new(CmdGetClasses)
	ans := new(AnsGetClasses)

	if !connected {
		ans.Msg = "Not connected"
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	rcmd := new(RemoteCmdGetClasses)
	rcmd.Requester = cmd.Requester
	rans := new(RemoteAnsGetClasses)

	b, _ := json.Marshal(rcmd)
	result, err := connection.contract.EvaluateTransaction("GetClasses", string(b))
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to evaluate transaction: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	err = json.Unmarshal(result, rans)
	if err != nil {
		ans.Msg = fmt.Sprintf("Failed to unmarshal result: %s\n", err.Error())
		b, _ := json.Marshal(ans)
		return vbtocs(b)
	}

	ans.Msg = rans.Msg
	ans.Result = rans.Result
	ans.Classes = rans.Classes
	ans.ChannelId = rans.ChannelId
	ans.TxId = rans.TxId
	b1, _ := json.Marshal(ans)
	return vbtocs(b1)
}

func main() {
	// Necessario per compilare come libreria C-shared, ma non viene mai eseguito
}
