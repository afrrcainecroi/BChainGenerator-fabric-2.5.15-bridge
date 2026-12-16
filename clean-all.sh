#!/bin/bash

echo "🧹 Inizio pulizia totale dell'ambiente Fabric..."

# ==============================================================================
# 1. Abbattimento Container e Volumi (Il Ledger)
# ==============================================================================
echo "-> Spegnimento container e rimozione volumi..."

# Usiamo gli script down generati, passandogli il flag -v per distruggere i volumi
for i in 1 2 3 4; do
  if [ -f "./host${i}down.sh" ]; then
    ./host${i}down.sh -v
  fi
done

# Passaggio di sicurezza: forza la rimozione di eventuali container orfani e della rete
echo "-> Pulizia profonda di Docker..."
docker rm -f $(docker ps -aq) 2>/dev/null
docker volume prune -f
docker network rm kvdevel 2>/dev/null

# ==============================================================================
# 2. Rimozione File Generati (Artefatti e Configurazioni)
# ==============================================================================
echo "-> Rimozione dei file fisici generati da Guile..."

rm -rf crypto-config/
rm -rf channel-artifacts/
rm -rf base/
rm -f configtx.yaml
rm -f host*.yaml
rm -f host*up.sh host*down.sh
rm -f join-channel.sh

echo "✅ Ambiente completamente ripulito. Tabula rasa completata!"