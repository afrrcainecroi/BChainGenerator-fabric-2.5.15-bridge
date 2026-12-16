rm -rf channel-artifacts
mkdir -p channel-artifacts
docker run --rm -v "$PWD":/this hyperledger/fabric-tools:2.5.15 /bin/bash -c "cd /this; configtxgen -configPath /this/ -profile TwoOrgsChannel -outputBlock ./channel-artifacts/kvdevel.block -channelID kvdevel"
sudo chown -R $USER:$USER channel-artifacts
