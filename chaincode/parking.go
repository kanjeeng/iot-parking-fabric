package main

import (
	"encoding/json"
	"fmt"
	"log"
	"strconv"

	"github.com/hyperledger/fabric-contract-api-go/contractapi"
)

// SmartContract untuk parking
type SmartContract struct {
	contractapi.Contract
}

// ParkingSpot mendefinisikan struktur data parkir
type ParkingSpot struct {
	ID        string `json:"ID"`        // Misal: "A1", "A2"
	Status    string `json:"status"`    // "VACANT" atau "OCCUPIED"
	Timestamp int64  `json:"timestamp"` // Waktu update terakhir
	VehicleID string `json:"vehicleID"` // Plat nomor
}

// InitLedger menambahkan data awal (slot parkir) ke ledger
func (s *SmartContract) InitLedger(ctx contractapi.TransactionContextInterface) error {
	log.Println("== InitLedger dipanggil ==")
	spots := []ParkingSpot{
		{ID: "A1", Status: "VACANT", Timestamp: 0, VehicleID: ""},
		{ID: "A2", Status: "VACANT", Timestamp: 0, VehicleID: ""},
		{ID: "A3", Status: "VACANT", Timestamp: 0, VehicleID: ""},
		{ID: "B1", Status: "VACANT", Timestamp: 0, VehicleID: ""},
	}

	for _, spot := range spots {
		spotJSON, err := json.Marshal(spot)
		if err != nil {
			return err
		}

		err = ctx.GetStub().PutState(spot.ID, spotJSON)
		if err != nil {
			return fmt.Errorf("gagal menambahkan spot %s: %v", spot.ID, err)
		}
		log.Printf("Menambahkan Spot: %s", spot.ID)
	}
	return nil
}

// UpdateSpotStatus (Fungsi inti IoT)
// Dipanggil oleh sensor untuk mengubah status slot parkir
func (s *SmartContract) UpdateSpotStatus(ctx contractapi.TransactionContextInterface, spotID string, newStatus string, vehicleID string, timestampStr string) error {
	log.Printf("== UpdateSpotStatus dipanggil untuk %s ==\n", spotID)

	timestamp, err := strconv.ParseInt(timestampStr, 10, 64)
	if err != nil {
		return fmt.Errorf("timestamp tidak valid: %v", err)
	}
	
	spotJSON, err := ctx.GetStub().GetState(spotID)
	if err != nil {
		return fmt.Errorf("gagal membaca state: %v", err)
	}
	if spotJSON == nil {
		return fmt.Errorf("spot parkir %s tidak ditemukan", spotID)
	}

	var spot ParkingSpot
	err = json.Unmarshal(spotJSON, &spot)
	if err != nil {
		return err
	}

	// Update data
	spot.Status = newStatus
	spot.Timestamp = timestamp
	
	if newStatus == "VACANT" {
		spot.VehicleID = "" // Kosongkan plat nomor jika kosong
	} else {
		spot.VehicleID = vehicleID
	}

	updatedSpotJSON, err := json.Marshal(spot)
	if err != nil {
		return err
	}

	// Tulis kembali ke ledger
	log.Printf("Spot %s diupdate: %s", spotID, newStatus)
	return ctx.GetStub().PutState(spotID, updatedSpotJSON)
}

// QuerySpot mengembalikan data 1 slot parkir
func (s *SmartContract) QuerySpot(ctx contractapi.TransactionContextInterface, spotID string) (*ParkingSpot, error) {
	spotJSON, err := ctx.GetStub().GetState(spotID)
	if err != nil {
		return nil, fmt.Errorf("gagal membaca state: %v", err)
	}
	if spotJSON == nil {
		return nil, fmt.Errorf("spot parkir %s tidak ditemukan", spotID)
	}

	var spot ParkingSpot
	err = json.Unmarshal(spotJSON, &spot)
	if err != nil {
		return nil, err
	}

	return &spot, nil
}

// QueryAllSpots mengembalikan semua data slot parkir
func (s *SmartContract) QueryAllSpots(ctx contractapi.TransactionContextInterface) ([]*ParkingSpot, error) {
	startKey := ""
	endKey := "" // Kueri semua key

	resultsIterator, err := ctx.GetStub().GetStateByRange(startKey, endKey)
	if err != nil {
		return nil, err
	}
	defer resultsIterator.Close()

	var spots []*ParkingSpot
	for resultsIterator.HasNext() {
		queryResponse, err := resultsIterator.Next()
		if err != nil {
			return nil, err
		}

		var spot ParkingSpot
		err = json.Unmarshal(queryResponse.Value, &spot)
		if err != nil {
			// Coba lewati key yang bukan JSON (misal key internal)
			log.Printf("Non-JSON key dilewati: %s", queryResponse.Key)
			continue
		}

		// Hanya tambahkan jika itu adalah spot parkir kita (A1, B1, dll)
		if len(spot.ID) > 0 && (spot.ID[0] == 'A' || spot.ID[0] == 'B') {
			spots = append(spots, &spot)
		}
	}

	return spots, nil
}

func main() {
	chaincode, err := contractapi.NewChaincode(&SmartContract{})
	if err != nil {
		log.Panicf("Error membuat chaincode: %v", err)
	}

	if err := chaincode.Start(); err != nil {
		log.Panicf("Error menjalankan chaincode: %v", err)
	}
}
