'use strict';

const { connect, Contract, Identity, Signer, signers } = require('@hyperledger/fabric-gateway');
const grpc = require('@grpc/grpc-js');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

// --- Konfigurasi ---
const channelName = 'mychannel';
const chaincodeName = 'parking';
const mspId = 'Org1MSP';

// Path ke materi kripto
const cryptoPath = path.resolve(__dirname, '..', 'artifacts', 'crypto-config', 'peerOrganizations', 'org1.example.com');
const certPath = path.resolve(cryptoPath, 'users', 'User1@org1.example.com', 'msp', 'signcerts', 'User1@org1.example.com-cert.pem');
const keyDirPath = path.resolve(cryptoPath, 'users', 'User1@org1.example.com', 'msp', 'keystore');
// --- PATH SERTIFIKAT TLS PEER ---
const tlsCertPath = path.resolve(cryptoPath, 'peers', 'peer0.org1.example.com', 'tls', 'ca.crt'); // CA Root Cert untuk TLS Peer
// ---------------------------------

// Endpoint Peer
const peerEndpoint = 'localhost:7051'; // Alamat peer dari luar container
const peerHostAlias = 'peer0.org1.example.com'; // Nama host di sertifikat TLS peer
// -------------------

// --- FUNGSI KONEKSI GRPC (TLS ENABLED) ---
async function newGrpcConnection() {
    const tlsRootCert = await fs.promises.readFile(tlsCertPath);
    // Membuat kredensial aman menggunakan sertifikat CA TLS Peer
    const tlsCredentials = grpc.credentials.createSsl(tlsRootCert);
    return new grpc.Client(peerEndpoint, tlsCredentials, {
        // Penting: override nama host target agar cocok dengan sertifikat TLS peer
        'grpc.ssl_target_name_override': peerHostAlias,
    });
}
// ----------------------------------------

async function newIdentity() {
    const credentials = await fs.promises.readFile(certPath);
    return { mspId, credentials };
}

async function newSigner() {
    const files = await fs.promises.readdir(keyDirPath);
    const keyPath = path.resolve(keyDirPath, files[0]);
    const privateKeyPem = await fs.promises.readFile(keyPath);
    const privateKey = crypto.createPrivateKey(privateKeyPem);
    return signers.newPrivateKeySigner(privateKey);
}


// --- FUNGSI SIMULASI IOT (Sama seperti sebelumnya) ---
async function runSimulation(contract) {
    console.log('\n--- 🚀 Memulai Simulasi Sensor Parkir IOT ---');
    
    const parkingSpots = ['A1', 'A2', 'A3', 'B1'];
    
    try {
        // Loop simulasi
        for (let i = 0; i < 10; i++) {
            // 1. Pilih spot dan status acak
            const spotID = parkingSpots[Math.floor(Math.random() * parkingSpots.length)];
            const isOccupied = Math.random() < 0.5; // 50% kans
            const newStatus = isOccupied ? 'OCCUPIED' : 'VACANT';
            const vehicleID = isOccupied ? `B${Math.floor(1000 + Math.random() * 9000)}XYZ` : '';
            const timestamp = Date.now().toString(); // Kirim sebagai string

            console.log(`\n[SENSOR] Mengirim update: Spot ${spotID} -> ${newStatus} (Plat: ${vehicleID || 'N/A'})`);

            // 2. Kirim transaksi (UpdateSpotStatus)
            await contract.submitTransaction(
                'UpdateSpotStatus',
                spotID,
                newStatus,
                vehicleID,
                timestamp // Argumen ke-5 sekarang timestamp string
            );
            
            console.log(`[BLOCKCHAIN] ✅ Transaksi sukses di-commit.`);

            // 3. Jeda simulasi
            await new Promise(resolve => setTimeout(resolve, 2000)); // Jeda 2 detik
        }

        console.log('\n--- 🏁 Simulasi Selesai ---');

        // 4. Query semua data di akhir
        console.log('\n--- 📊 Query Status Akhir Parkir ---');
        const resultBytes = await contract.evaluateTransaction('QueryAllSpots');
        const resultJson = Buffer.from(resultBytes).toString('utf8');
        const result = JSON.parse(resultJson);
        console.log(JSON.stringify(result, null, 2));

    } catch (error) {
        console.error('--- ❌ ERROR saat simulasi ---');
        // Tampilkan detail error gRPC jika ada
        if (error.cause) {
            console.error('Detail Penyebab:', error.cause);
        } else {
            console.error(error);
        }
    }
}

// --- FUNGSI UTAMA ---
async function main() {
    let client;
    let gateway;
    
    try {
        console.log('--- 1. Menyiapkan koneksi gRPC ke Peer (TLS Enabled) ---'); // Update pesan log
        client = await newGrpcConnection();

        console.log('--- 2. Menghubungkan ke Gateway Fabric ---');
        gateway = connect({
            client,
            identity: await newIdentity(),
            signer: await newSigner(),
        });

        console.log('--- 3. Mendapatkan koneksi ke Channel & Contract ---');
        const network = gateway.getNetwork(channelName);
        const contract = network.getContract(chaincodeName);

        // Menjalankan simulasi
        await runSimulation(contract);

    } catch (error) {
        console.error('*** KONEKSI GAGAL:', error);
        process.exit(1);
    } finally {
        if (gateway) {
            gateway.close();
        }
        if (client) {
            client.close();
        }
        console.log('--- Koneksi ditutup ---');
    }
}

main().catch(error => {
    console.error('*** Aplikasi Gagal:', error);
    process.exit(1);
});