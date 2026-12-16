#!/bin/bash

if ! command -v jq &> /dev/null; then
  echo "Installazione di 'jq' necessaria per il parsing JSON..."
  sudo apt update && sudo apt install -y jq
fi

CC_NAME="fabcar"
CC_VERSION="1.0"
CHANNEL_NAME="kvdevel"
DOMAIN="kvdevel.com"
ORDERER_CA="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/ordererOrganizations/${DOMAIN}/orderers/orderer.${DOMAIN}/tls/ca.crt"

echo "=========================================================="
echo " 0. Pre-Pull Immagini Compilatore (Prevenzione Timeout)"
echo "=========================================================="
docker pull hyperledger/fabric-ccenv:2.5.15
docker pull hyperledger/fabric-baseos:2.5.15

echo "=========================================================="
echo " 1. Inizializzazione Go Mod e Vendoring (via Docker)"
echo "=========================================================="
docker exec cli_org1 bash -c "cd /opt/gopath/src/github.com/chaincode && if [ ! -f go.mod ]; then go mod init ${CC_NAME}; fi && GO111MODULE=on go mod tidy && GO111MODULE=on go mod vendor"

echo "=========================================================="
echo " 2. Package Chaincode"
echo "=========================================================="
docker exec cli_org1 peer lifecycle chaincode package ./channel-artifacts/${CC_NAME}.tar.gz --path /opt/gopath/src/github.com/chaincode/ --lang golang --label ${CC_NAME}_${CC_VERSION}

echo "=========================================================="
echo " 3. Install Chaincode sui Peer"
echo "=========================================================="
echo "Installazione su Org1..."
docker exec cli_org1 peer lifecycle chaincode install ./channel-artifacts/${CC_NAME}.tar.gz
echo "Installazione su Org2..."
docker exec cli_org2 peer lifecycle chaincode install ./channel-artifacts/${CC_NAME}.tar.gz

echo "Attendiamo 20 secondi per l'elezione del leader Raft..."
sleep 20

echo "=========================================================="
echo " 4. Recupero Package ID"
echo "=========================================================="
CC_PACKAGE_ID=$(docker exec cli_org1 peer lifecycle chaincode queryinstalled -O json | jq -r '.installed_chaincodes[] | select(.label=="'${CC_NAME}_${CC_VERSION}'") | .package_id')
if [ -z "$CC_PACKAGE_ID" ]; then echo "ERRORE: Package ID non trovato!"; exit 1; fi
echo "Package ID: $CC_PACKAGE_ID"

echo "=========================================================="
echo " 5. Calcolo Sequence Versionamento"
echo "=========================================================="
SEQUENCE=$(docker exec cli_org1 peer lifecycle chaincode queryapproved --channelID $CHANNEL_NAME --name $CC_NAME -O json 2>/dev/null | jq -r '.sequence' || echo 0)
if [ "$SEQUENCE" == "null" ] || [ -z "$SEQUENCE" ]; then SEQUENCE=0; fi
SEQUENCE=$((SEQUENCE + 1))
echo "Sequence calcolato: $SEQUENCE"

echo "=========================================================="
echo " 6. Approve per ogni Organizzazione"
echo "=========================================================="
echo "Approvazione Org1..."
docker exec cli_org1 peer lifecycle chaincode approveformyorg -o orderer.${DOMAIN}:7050 --ordererTLSHostnameOverride orderer.${DOMAIN} --tls --cafile $ORDERER_CA --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --package-id $CC_PACKAGE_ID --sequence $SEQUENCE
echo "Approvazione Org2..."
docker exec cli_org2 peer lifecycle chaincode approveformyorg -o orderer.${DOMAIN}:7050 --ordererTLSHostnameOverride orderer.${DOMAIN} --tls --cafile $ORDERER_CA --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --package-id $CC_PACKAGE_ID --sequence $SEQUENCE

echo "=========================================================="
echo " 7. Commit del Chaincode sul Canale"
echo "=========================================================="
COMMIT_CMD="docker exec cli_org1 peer lifecycle chaincode commit -o orderer.${DOMAIN}:7050 --ordererTLSHostnameOverride orderer.${DOMAIN} --tls --cafile $ORDERER_CA --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --sequence $SEQUENCE"
COMMIT_CMD="$COMMIT_CMD --peerAddresses peer0.org1.kvdevel.com:7051 --tlsRootCertFiles /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/org1.kvdevel.com/peers/peer0.org1.kvdevel.com/tls/ca.crt"
COMMIT_CMD="$COMMIT_CMD --peerAddresses peer0.org2.kvdevel.com:7151 --tlsRootCertFiles /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/org2.kvdevel.com/peers/peer0.org2.kvdevel.com/tls/ca.crt"
echo "Esecuzione stringa di commit..."
eval $COMMIT_CMD

echo "=========================================================="
echo " 8. Verifica Commit"
echo "=========================================================="
docker exec cli_org1 peer lifecycle chaincode querycommitted --channelID $CHANNEL_NAME --name $CC_NAME
