# la verisone di go
# go version go1.25.8 linux/amd64

# 1. Pulizia drastica
rm -rf vendor go.sum
go clean -modcache

# 2. Re-inizializzazione con versione specifica (v1.11.0 è stabile)
go get github.com/hyperledger/fabric-gateway@v1.11.0
go mod tidy
CGO_ENABLED=1 go build -mod=mod -o libfabric_client.so -buildmode=c-shared assetTransfer-c.go
cp libfabric_client.so /volume1/sources/NEW_DEVS/LISP/guile-development/
cp libfabric_client.so /new_devs/usr/local/mtfa-guile-libs/mtfa/
cp libfabric_client.h /volume1/sources/NEW_DEVS/LISP/guile-development/
