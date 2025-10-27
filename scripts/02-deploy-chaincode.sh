#!/bin/bash
set -e

export CHANNEL_NAME="mychannel"
export CC_NAME="parking"
export CC_SRC_PATH="/opt/gopath/src/github.com/hyperledger/fabric/peer/chaincode"
export CC_VERSION="1.0"
export CC_SEQUENCE="1"

# Env Var untuk Peer, Orderer, dan TLS
export CORE_PEER_TLS_ENABLED=true # <-- AKTIFKAN TLS
export CORE_PEER_LOCALMSPID="Org1MSP"
export CORE_PEER_ADDRESS="peer0.org1.example.com:7051"
export CORE_PEER_MSPCONFIGPATH="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/org1.example.com/users/Admin@org1.example.com/msp"
export ORDERER_ADDRESS="orderer.example.com:7050"
# Path ke sertifikat CA TLS Peer (digunakan saat menghubungi Peer lain, atau dirinya sendiri)
export PEER0_ORG1_CA="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/org1.example.com/peers/peer0.org1.example.com/tls/ca.crt"
# Path ke sertifikat CA TLS Orderer (digunakan saat menghubungi Orderer)
export ORDERER_CA="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/ordererOrganizations/example.com/orderers/orderer.example.com/msp/tlscacerts/tlsca.example.com-cert.pem" # <-- Pastikan path ini benar

echo "--- 1. Membuat Channel ---"
# Tambahkan --tls dan --cafile untuk orderer
peer channel create -o $ORDERER_ADDRESS -c $CHANNEL_NAME -f ./channel-artifacts/${CHANNEL_NAME}.tx --outputBlock ./channel-artifacts/${CHANNEL_NAME}.block --tls --cafile $ORDERER_CA

echo "--- 2. Join Peer ke Channel ---"
# Tambahkan --tls dan --cafile untuk orderer (diperlukan untuk mengambil genesis block)
peer channel join -b ./channel-artifacts/${CHANNEL_NAME}.block --tls --cafile $ORDERER_CA

echo "--- 3. Package Chaincode (Parking) ---"
peer lifecycle chaincode package ${CC_NAME}.tar.gz --path ${CC_SRC_PATH} --lang golang --label ${CC_NAME}_${CC_VERSION}

echo "--- 4. Install Chaincode di Peer ---"
# Tambahkan --peerAddresses dan --tlsRootCertFiles untuk peer
peer lifecycle chaincode install ${CC_NAME}.tar.gz --peerAddresses $CORE_PEER_ADDRESS --tlsRootCertFiles $PEER0_ORG1_CA

# Dapatkan Package ID
# Tambahkan --peerAddresses dan --tlsRootCertFiles
export CC_PACKAGE_ID=$(peer lifecycle chaincode queryinstalled --peerAddresses $CORE_PEER_ADDRESS --tlsRootCertFiles $PEER0_ORG1_CA | grep "${CC_NAME}_${CC_VERSION}" | awk '{print $3}' | sed 's/.$//')
echo "Package ID: $CC_PACKAGE_ID"

echo "--- 5. Approve Chaincode ---"
# Tambahkan --tls dan --cafile untuk orderer
peer lifecycle chaincode approveformyorg -o $ORDERER_ADDRESS --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --sequence $CC_SEQUENCE --init-required --package-id ${CC_PACKAGE_ID} --waitForEvent --tls --cafile $ORDERER_CA

echo "--- 6. Commit Chaincode ---"
# Tambahkan --tls, --cafile untuk orderer, dan --tlsRootCertFiles untuk peer(s)
peer lifecycle chaincode commit -o $ORDERER_ADDRESS --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --sequence $CC_SEQUENCE --init-required --peerAddresses $CORE_PEER_ADDRESS --tlsRootCertFiles $PEER0_ORG1_CA --waitForEvent --tls --cafile $ORDERER_CA

echo "--- 7. Inisialisasi Ledger (InitLedger) ---"
# Tambahkan --tls, --cafile untuk orderer, dan --tlsRootCertFiles untuk peer(s)
peer chaincode invoke -o $ORDERER_ADDRESS -C $CHANNEL_NAME -n $CC_NAME --isInit -c '{"function":"InitLedger","Args":[]}' --waitForEvent --peerAddresses $CORE_PEER_ADDRESS --tlsRootCertFiles $PEER0_ORG1_CA --tls --cafile $ORDERER_CA

echo "--- ✅ Chaincode berhasil di-deploy (dengan TLS) ---"