## Penjelasan File Berdasarkan Alur Eksekusi

Berikut adalah penjelasan fungsi setiap file penting berdasarkan urutan penggunaannya saat Anda menjalankan proyek ini:

---

### Tahap 1: Persiapan Awal & Konfigurasi

File-file ini adalah *input* awal yang mendefinisikan jaringan Anda sebelum dijalankan.

1.  **`config/crypto-config.yaml`**:
    * **Kapan Digunakan:** Awal (sebelum generate artifacts).
    * **Oleh Siapa/Apa:** Dibaca oleh alat `cryptogen` (dipanggil oleh skrip `01-generate-artifacts.sh`).
    * **Fungsi:** Bertindak sebagai *blueprint* untuk `cryptogen` membuat struktur folder `artifacts/crypto-config/` yang berisi semua sertifikat digital (identitas) dan kunci privat untuk Orderer, Organisasi Peer (Org1), Peer (`peer0`), Admin Org1, dan User1 Org1. Ini adalah dasar dari keamanan dan identitas jaringan (MSP).

2.  **`config/configtx.yaml`**:
    * **Kapan Digunakan:** Awal (sebelum generate artifacts).
    * **Oleh Siapa/Apa:** Dibaca oleh alat `configtxgen` (dipanggil oleh skrip `01-generate-artifacts.sh`).
    * **Fungsi:** Bertindak sebagai *blueprint* untuk `configtxgen` membuat:
        * `artifacts/channel-artifacts/genesis.block`: Blok konfigurasi awal untuk *system channel* Orderer. Berisi definisi organisasi awal, *policy*, dan *capability*.
        * `artifacts/channel-artifacts/mychannel.tx`: File transaksi konfigurasi untuk membuat *application channel* `mychannel`. Berisi definisi organisasi yang boleh bergabung (Org1) dan *policy* spesifik channel tersebut (termasuk *policy* `LifecycleEndorsement` yang kita perbaiki).

3.  **`.env`**:
    * **Kapan Digunakan:** Saat menjalankan jaringan (`docker-compose up`).
    * **Oleh Siapa/Apa:** Dibaca oleh `docker-compose`.
    * **Fungsi:** Menyediakan nilai untuk variabel `IMAGE_TAG` yang digunakan di `docker-compose.yaml` untuk menentukan versi image Docker Fabric yang akan diunduh/digunakan (misal: `hyperledger/fabric-peer:2.5`).

---

### Tahap 2: Generate Artifacts

Langkah ini menciptakan file-file konfigurasi dan identitas yang sebenarnya.

4.  **`scripts/01-generate-artifacts.sh`**:
    * **Kapan Digunakan:** Langkah pertama eksekusi (`./scripts/01-generate-artifacts.sh`).
    * **Oleh Siapa/Apa:** Dijalankan oleh Anda di terminal *host*.
    * **Fungsi:** Mengotomatiskan pemanggilan `cryptogen` dan `configtxgen` menggunakan file-file dari `config/`. Membersihkan *artifacts* lama dan menghasilkan yang baru di folder `artifacts/`.

5.  **`artifacts/` (Folder Hasil)**:
    * **Kapan Digunakan:** Setelah `01-generate-artifacts.sh` selesai. Digunakan saat `docker-compose up` dan saat `02-deploy-chaincode.sh` dijalankan.
    * **Oleh Siapa/Apa:** Dihasilkan oleh `01-generate-artifacts.sh`. Dibaca oleh `docker-compose` (untuk *mounting*) dan `peer` CLI (di dalam container `cli`).
    * **Fungsi:** Berisi output nyata:
        * `crypto-config/`: Struktur folder MSP dengan file `.pem` (sertifikat & kunci).
        * `channel-artifacts/`: File `genesis.block` dan `mychannel.tx`.

---

### Tahap 3: Persiapan Chaincode

Menyiapkan smart contract sebelum di-deploy.

6.  **`chaincode/parking.go`**:
    * **Kapan Digunakan:** Dibaca saat `go mod tidy` dan saat chaincode di-*package* & di-*build*.
    * **Oleh Siapa/Apa:** Ditulis oleh developer (Anda). Dibaca oleh Go compiler (via `go mod tidy` di host, dan oleh *peer* saat `install`).
    * **Fungsi:** Kode sumber smart contract Anda yang berisi logika bisnis (`InitLedger`, `UpdateSpotStatus`, `QueryAllSpots`).

7.  **`chaincode/go.mod`**:
    * **Kapan Digunakan:** Saat `go mod tidy`.
    * **Oleh Siapa/Apa:** Dibuat/diedit oleh developer. Dibaca oleh `go mod tidy`.
    * **Fungsi:** Mendefinisikan nama modul Go (`parking`), versi Go yang digunakan (`go 1.18`), dan dependensi yang dibutuhkan (`require github.com/hyperledger/fabric-contract-api-go ...`).

8.  **`chaincode/go.sum`**:
    * **Kapan Digunakan:** Saat chaincode di-*build* oleh *peer*.
    * **Oleh Siapa/Apa:** Dihasilkan oleh `go mod tidy`. Dibaca oleh Go compiler (di dalam container *builder* yang dijalankan *peer*).
    * **Fungsi:** Berisi *checksum* dari dependensi yang diunduh. Memastikan integritas dan reprodusibilitas *build*. **Penting agar `peer lifecycle chaincode install` berhasil.**

---

### Tahap 4: Menjalankan Jaringan

Menghidupkan container-container Fabric.

9.  **`docker-compose.yaml`**:
    * **Kapan Digunakan:** Saat menjalankan `docker-compose up -d`.
    * **Oleh Siapa/Apa:** Ditulis oleh developer. Dibaca oleh `docker-compose`.
    * **Fungsi:** Instruksi lengkap untuk `docker-compose` membuat dan mengkonfigurasi container `orderer.example.com`, `peer0.org1.example.com`, dan `cli`. Ini termasuk:
        * Menentukan image Docker yang digunakan (menggunakan `IMAGE_TAG` dari `.env`).
        * Mengatur variabel environment untuk setiap container (sangat penting untuk konfigurasi Fabric, termasuk **pengaturan TLS**).
        * Me-*mount* volume: menghubungkan folder `artifacts/` dari *host* ke path yang benar di dalam container, serta membuat *named volumes* untuk data persisten.
        * Memetakan port (misal: 7051 peer ke 7051 host).
        * Menentukan dependensi antar container.
        * Menghubungkan semua container ke jaringan `parking-net`.

---

### Tahap 5: Deploy Chaincode

Mengaktifkan smart contract di jaringan yang berjalan.

10. **`scripts/02-deploy-chaincode.sh`**:
    * **Kapan Digunakan:** Setelah jaringan berjalan (`docker exec cli ...`).
    * **Oleh Siapa/Apa:** Dijalankan oleh Anda (via `docker exec`) **di dalam container `cli`**.
    * **Fungsi:** Rangkaian perintah `peer` CLI yang berinteraksi dengan Orderer dan Peer (melalui koneksi **TLS**) untuk:
        * Membuat channel (`peer channel create`).
        * Membuat peer bergabung (`peer channel join`).
        * Mem-package chaincode Go dari folder yang di-*mount* (`peer lifecycle chaincode package`).
        * Menginstal package ke peer (`peer lifecycle chaincode install`).
        * Menyetujui definisi chaincode (`peer lifecycle chaincode approveformyorg`).
        * Me-commit definisi ke channel (`peer lifecycle chaincode commit`).
        * Menginisialisasi chaincode (`peer chaincode invoke --isInit`).

---

### Tahap 6: Persiapan & Menjalankan Aplikasi Klien

Menyiapkan dan menjalankan simulator IoT.

11. **`client-app/package.json`**:
    * **Kapan Digunakan:** Saat menjalankan `npm install`.
    * **Oleh Siapa/Apa:** Dibuat oleh developer. Dibaca oleh `npm`.
    * **Fungsi:** Mendaftar dependensi Node.js yang dibutuhkan (`@hyperledger/fabric-gateway`, `grpc`) dan mendefinisikan skrip (`"start": "node iot-simulator.js"`).

12. **`client-app/node_modules/` (Folder Hasil)**:
    * **Kapan Digunakan:** Saat menjalankan `node iot-simulator.js`.
    * **Oleh Siapa/Apa:** Dihasilkan oleh `npm install`. Dibaca oleh Node.js runtime.
    * **Fungsi:** Berisi kode library dependensi yang sudah diunduh.

13. **`client-app/iot-simulator.js`**:
    * **Kapan Digunakan:** Langkah terakhir (`node iot-simulator.js`).
    * **Oleh Siapa/Apa:** Ditulis oleh developer. Dieksekusi oleh Node.js runtime.
    * **Fungsi:**
        * Membaca path sertifikat/kunci dari konstanta di dalamnya (yang merujuk ke folder `artifacts/`).
        * Membuat koneksi **gRPC TLS** ke Peer Gateway.
        * Menjalankan loop simulasi: membuat data parkir acak.
        * Mengirim proposal transaksi (`submitTransaction`) ke Gateway untuk fungsi `UpdateSpotStatus`.
        * Menunggu konfirmasi commit.
        * Setelah loop, mengirim query (`evaluateTransaction`) untuk fungsi `QueryAllSpots`.
        * Menampilkan hasil query.
        * Menutup koneksi.

Semoga urutan dan penjelasan ini membantu Anda memahami bagaimana setiap file berkontribusi pada keseluruhan alur kerja implementasi!