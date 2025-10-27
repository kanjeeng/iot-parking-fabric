#!/bin/bash
# Pindah ke direktori utama proyek
set -e

cd "$(dirname "$0")"/..

# Hapus artifacts lama
echo "--- Menghapus artifacts lama ---"
rm -rf artifacts/channel-artifacts
rm -rf artifacts/crypto-config
mkdir -p artifacts/channel-artifacts
mkdir -p artifacts/crypto-config

# Set Fabric Binaries Path (Asumsi sudah di-install)
# export PATH=${PATH}:/path/to/your/fabric-samples/bin
export FABRIC_CFG_PATH=${PWD}/config

# 1. Generate Crypto Material
echo "--- Membuat sertifikat (cryptogen) ---"
cryptogen generate --config=./config/crypto-config.yaml --output=./artifacts/crypto-config

# 2. Generate Genesis Block
echo "--- Membuat Genesis Block (configtxgen) ---"
configtxgen -profile OneOrgOrdererGenesis -outputBlock ./artifacts/channel-artifacts/genesis.block -channelID system-channel

# 3. Generate Channel Transaction
echo "--- Membuat Channel Transaction (configtxgen) ---"
export CHANNEL_NAME=mychannel
configtxgen -profile OneOrgChannel -outputCreateChannelTx ./artifacts/channel-artifacts/mychannel.tx -channelID $CHANNEL_NAME

echo "--- ✅ Artifacts berhasil dibuat ---"